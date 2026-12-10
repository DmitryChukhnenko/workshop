"""Assemble 03_er.pdf from the editor PNGs and the current MySQL schema."""

import argparse
from dataclasses import dataclass, field
from html import escape
from math import ceil, floor
import os
from pathlib import Path
import re
from xml.etree import ElementTree

from PIL import Image
from reportlab.lib import colors
from reportlab.lib.pagesizes import A3, landscape, portrait
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas
from reportlab.platypus import Paragraph, Table, TableStyle


INK = colors.HexColor("#171a1d")
GRAY = colors.HexColor("#525b63")
RULE = colors.HexColor("#cdd2d7")
PALE = colors.HexColor("#eef1f3")
MARGIN = 45
BOTTOM = 64

GROUPS = [
    ("Адреса и магазины", """
        country region settlement street house apartment shop
    """),
    ("Клиенты, сотрудники и бонусы", """
        client contact employee job_position bonus_operation
    """),
    ("Продажа, оплата и возврат", """
        receipt receipt_item cash_operation sale_return
    """),
    ("Ассортимент, поставщики и склад", """
        supplier supplier_bank_account bank supplier_product product product_price warehouse_type stock_operation
    """),
    ("Закрытие и аудит", """
        period_close audit_log
    """),
]

TITLES = {
    "country": "Страна", "region": "Регион", "settlement": "Населённый пункт",
    "street": "Улица", "house": "Дом", "apartment": "Квартира или помещение",
    "shop": "Магазин", "client": "Клиент", "contact": "Контакт",
    "employee": "Сотрудник", "job_position": "Должность", "bonus_operation": "Бонусная операция",
    "receipt": "Чек", "receipt_item": "Товарная позиция чека", "cash_operation": "Кассовая операция",
    "sale_return": "Полный возврат", "supplier": "Поставщик",
    "supplier_bank_account": "Расчётный счёт поставщика", "bank": "Банк",
    "supplier_product": "Связь поставщика и товара", "product": "Товар",
    "product_price": "Цена товара на дату", "warehouse_type": "Вид склада",
    "stock_operation": "Складское движение", "period_close": "Запуск закрытия периода",
    "audit_log": "Журнал изменений",
}

FIELD_HELP = {
    ("bank", "domestic_bank_code"): "БИК российского банка",
    ("bank", "correspondent_account"): "Корреспондентский счёт банка",
    ("bank", "registration_number"): "ОГРН банка",
    ("bank", "tax_id"): "ИНН банка",
    ("bank", "name"): "Наименование банка",
    ("supplier", "registration_number"): "ОГРН поставщика",
    ("supplier", "tax_registration_code"): "КПП поставщика",
    ("supplier", "tax_id"): "ИНН поставщика",
    ("supplier_bank_account", "settlement_account"): "Номер расчётного счёта",
    ("receipt", "bonus_rate"): "Ставка начисления в процентах",
    ("receipt_item", "catalog_unit_price"): "Цена единицы при продаже до скидки",
    ("receipt_item", "discount_percent"): "Процент скидки по позиции",
    ("sale_return", "reason"): "Основание полного возврата",
    ("period_close", "run_id"): "UUID запуска",
    ("period_close", "period_start"): "Начало периода",
    ("period_close", "period_end"): "Конец периода",
    ("period_close", "mode"): "PREVIEW - расчёт, POST - проведение",
    ("period_close", "closed_at"): "Момент запуска сверки",
    ("audit_log", "event_time"): "Момент события",
    ("audit_log", "event_level"): "Уровень события",
    ("audit_log", "event_code"): "Код события",
    ("audit_log", "message_text"): "Описание события",
}

CONCEPT_DETAIL = [
    (
        "Клиенты, контакты и сотрудники",
        (0, 150, 391, 944),
        "Контакты относятся к клиентам или сотрудникам. Должность задаёт роль сотрудника.",
        True,
    ),
    (
        "Поставщик, банк и расчётный счёт",
        (392, 20, 1031, 257),
        "Расчётный счёт связывает поставщика с банком. Общие реквизиты банка ведутся отдельно.",
        False,
    ),
    (
        "Чек, оплата и возврат",
        (379, 251, 987, 990),
        "В позициях чека сохраняются количество, цена и скидка. По исходному чеку оформляется полный возврат.",
        True,
    ),
    (
        "Складские движения и адреса",
        (1012, 247, 1371, 939),
        "Остаток складывается из движений по товару, магазину и виду склада. Адрес магазина проходит через общую адресную иерархию.",
        True,
    ),
    (
        "Закрытие периода и журнал",
        (871, 975, 1320, 1227),
        "Проведённый чек связан с одним запуском закрытия. Журнал хранит события сверки и изменения сумм.",
        False,
    ),
]

DATA_DETAIL = [
    (
        "Магазин ссылается на помещение. Страна, регион, населённый пункт, улица и дом образуют адресную иерархию.",
        False,
    ),
    (
        "Владелец контакта определяется одной из двух ссылок. Бонусная операция связывает клиента и исходный чек.",
        False,
    ),
    (
        "Чек связан с одной оплатой. У возврата свой первичный ключ; обязательная уникальная ссылка на исходный чек допускает не более одного полного возврата.",
        False,
    ),
    (
        "supplier_product фиксирует пары поставщиков и товаров. Расход и возврат товара связаны с конкретной позицией чека.",
        True,
    ),
    (
        "period_close задаёт период, режим и фильтры. receipt.period_close_run_id отмечает проведение, audit_log.details хранит диагностические значения.",
        False,
    ),
]


@dataclass
class Column:
    name: str
    sql_type: str
    options: str
    comment: str


@dataclass
class ForeignKey:
    columns: tuple
    parent: str
    target: tuple
    delete_rule: str
    update_rule: str


@dataclass
class Relation:
    columns: list = field(default_factory=list)
    primary: tuple = ()
    indexes: list = field(default_factory=list)
    checks: list = field(default_factory=list)
    foreign: list = field(default_factory=list)


def column_list(value):
    return tuple(part.strip().strip(chr(96)) for part in value.split(","))


def read_schema(path):
    sql = path.read_text(encoding="utf-8-sig")
    tables = {}
    fk_pattern = re.compile(
        r"CONSTRAINT \w+ FOREIGN KEY \(([^)]+)\) REFERENCES (\w+) \(([^)]+)\)"
        r" ON DELETE (RESTRICT|NO ACTION|CASCADE|SET NULL)"
        r" ON UPDATE (RESTRICT|NO ACTION|CASCADE|SET NULL)"
    )

    def add_foreign(table, statement):
        match = fk_pattern.fullmatch(statement)
        if not match:
            raise ValueError(f"Не распознана строка внешнего ключа: {statement}")
        own, parent, target, delete, update = match.groups()
        table.foreign.append(ForeignKey(column_list(own), parent, column_list(target), delete, update))

    for name, body in re.findall(r"^CREATE TABLE (\w+) \(\n(.*?)^\) ENGINE=InnoDB", sql, re.M | re.S):
        table = tables[name] = Relation()
        for source in body.splitlines():
            line = source.strip().removesuffix(",")
            if line.startswith("PRIMARY KEY "):
                table.primary = column_list(line.partition("(")[2].removesuffix(")"))
            elif line.startswith(("UNIQUE KEY ", "KEY ")):
                match = re.fullmatch(r"(UNIQUE KEY|KEY) (\w+) \(([^)]+)\)", line)
                table.indexes.append((match[1], match[2], column_list(match[3])))
            elif line.startswith("CONSTRAINT "):
                if " FOREIGN KEY " in line:
                    add_foreign(table, line)
                else:
                    check = re.fullmatch(r"CONSTRAINT (\w+) (CHECK .+)", line)
                    table.checks.append((check[1], check[2]))
            else:
                col = re.fullmatch(r"(\w+) ([A-Z]+(?:\([0-9,]+\))?)(?: (.*))?", line)
                if not col:
                    raise ValueError(f"Не распознано поле {name}: {source}")
                options = col[3] or ""
                comment = re.search(r" COMMENT '(.*)'$", options)
                table.columns.append(Column(col[1], col[2], options, comment[1] if comment else ""))
    for name, constraint in re.findall(r"^ALTER TABLE (\w+)\s+ADD (CONSTRAINT.*?);", sql, re.M | re.S):
        add_foreign(tables[name], " ".join(constraint.split()))
    order = [name for _, members in GROUPS for name in members.split()]
    if set(order) != set(tables) or len(order) != len(tables):
        raise ValueError("Состав смысловых блоков не совпадает с 04_schema.sql.")
    if any(not t.primary or not t.columns for t in tables.values()):
        raise ValueError("В словаре отсутствуют первичные ключи или столбцы.")
    return tables


def register_fonts(directory):
    for name, filename in (
        ("Body", "calibri.ttf"),
        ("Bold", "calibrib.ttf"),
        ("Mono", "consola.ttf"),
    ):
        pdfmetrics.registerFont(TTFont(name, str(directory / filename)))
    pdfmetrics.registerFontFamily("Body", normal="Body", bold="Bold")


def style(name, size, leading, color=INK):
    return ParagraphStyle(name, fontName="Body", fontSize=size, leading=leading, textColor=color)


def mono(value):
    return f'<font name="Mono">{escape(value)}</font>'


class Document:
    def __init__(self, path):
        self.pdf = canvas.Canvas(str(path), pagesize=landscape(A3), pageCompression=1)
        self.pdf.setTitle("ER-модели базы данных wine_retail")
        self.pdf.setSubject("Инфологическая модель, EER-диаграмма и словарь данных")
        self.page = 0
        self.body = style("body", 17, 22)
        self.small = style("small", 13, 17, GRAY)
        self.caption = style("caption", 15, 20, GRAY)
        self.cell = style("cell", 11.1, 13.2)
        self.note = style("note", 10.1, 12.5, GRAY)

    def label(self, x, y, text, size, font="Body", color=INK):
        self.pdf.setFillColor(color)
        self.pdf.setFont(font, size)
        self.pdf.drawString(x, y, text)

    def paragraph(self, text, x, y, width, paragraph_style):
        obj = Paragraph(text, paragraph_style)
        _, height = obj.wrap(width, self.h)
        obj.drawOn(self.pdf, x, y - height)
        return y - height

    def begin(self, section, title, *, vertical=False):
        self.w, self.h = portrait(A3) if vertical else landscape(A3)
        self.pdf.setPageSize((self.w, self.h))
        self.page += 1
        self.label(MARGIN, self.h - 42, section, 13, color=GRAY)
        self.label(MARGIN, self.h - 93, title, 36, "Bold")
        self.pdf.setStrokeColor(RULE)
        self.pdf.setLineWidth(0.55)
        self.pdf.line(MARGIN, 48, self.w - MARGIN, 48)
        self.label(MARGIN, 28, "03   ER-модели базы данных", 11, color=GRAY)
        self.pdf.setFont("Body", 11)
        self.pdf.drawRightString(self.w - MARGIN, 28, str(self.page))
        return self.h - 115

    def end(self):
        self.pdf.showPage()

    def contents(self, tables, entries):
        y = self.begin("Проектирование и создание баз данных", "ER-модели базы данных")
        width = self.w - 2 * MARGIN
        self.label(MARGIN, y - 10, "Продажа и учёт товара в сети магазинов", 23, "Bold")
        y = self.paragraph(
            "Схема описывает покупку от оформления чека до оплаты, списания и полного возврата. "
            "Отдельный раздел показывает, как закрытие периода связывает сверку с журналом изменений.",
            MARGIN, y - 36, width - 58, self.body,
        )
        count_columns = sum(len(t.columns) for t in tables.values())
        count_foreign = sum(len(t.foreign) for t in tables.values())
        count_checks = sum(len(t.checks) for t in tables.values())
        y = self.paragraph(
            f"{mono('wine_retail')} &nbsp;·&nbsp; MySQL 8.0 &nbsp;·&nbsp; InnoDB &nbsp;·&nbsp; utf8mb4",
            MARGIN, y - 25, width, self.caption,
        )
        y = self.paragraph(
            f"Таблиц: {len(tables)}. Полей: {count_columns}. Внешних ключей: {count_foreign}. Ограничений CHECK: {count_checks}.",
            MARGIN, y - 6, width, self.body,
        )
        top = y - 52
        left_width = 480
        right = MARGIN + left_width + 59
        self.label(MARGIN, top, "Содержание", 23, "Bold")
        self.label(right, top, "Условные обозначения", 23, "Bold")
        cursor = top - 26
        for anchor, name, number, detail in entries:
            self.label(MARGIN, cursor - 16, name, 18, "Bold")
            self.pdf.setFont("Mono", 14)
            self.pdf.drawRightString(MARGIN + left_width - 8, cursor - 16, str(number))
            end = self.paragraph(detail, MARGIN, cursor - 26, left_width - 32, self.small)
            self.pdf.linkRect("", anchor, (MARGIN, end - 4, MARGIN + left_width, cursor + 2), relative=0, thickness=0)
            cursor = end - 25
        right_width = self.w - MARGIN - right
        y = top - 26
        for text in (
            "Черта у связи обозначает один экземпляр, круг обозначает необязательность, развилка обозначает множество. Комбинация двух символов задаёт минимум и максимум.",
            "В Workbench сплошная линия означает идентифицирующую связь. Внешний ключ такой связи входит в первичный ключ дочерней таблицы.",
            "В словаре PK означает первичный ключ, FK внешний ключ, UQ уникальность, NN обязательное поле, AI автоинкремент. NULL обозначает допустимое отсутствие значения.",
        ):
            y = self.paragraph(text, right, y, right_width, self.body) - 19
        self.end()

    def figure(self, section, title, desc, img, *, anchor=None, vertical=False, factor=None, notes=()):
        y = self.begin(section, title, vertical=vertical)
        if anchor:
            self.pdf.bookmarkPage(anchor)
            self.pdf.addOutlineEntry(section, anchor)
        available_width = self.w - 2 * MARGIN
        y = self.paragraph(desc, MARGIN, y, available_width, self.caption) - 18
        note_height = sum(Paragraph(t, self.small).wrap(available_width, self.h)[1] + 8 for t in notes)
        picture_floor = BOTTOM + note_height + (14 if notes else 0)
        factor_max = min(available_width / img.width, (y - picture_floor) / img.height)
        if factor is None:
            factor = min(factor_max, 1)
        elif factor > factor_max + 0.001:
            raise ValueError(f"Изображение не помещается при общем масштабе, страница {self.page}.")
        pic_w, pic_h = img.width * factor, img.height * factor
        pic_x = (self.w - pic_w) / 2
        pic_y = picture_floor + max(0, y - picture_floor - pic_h) * 0.52
        self.pdf.drawImage(ImageReader(img), pic_x, pic_y, pic_w, pic_h)
        note_y = pic_y - 20
        for t in notes:
            note_y = self.paragraph(t, MARGIN, note_y, available_width, self.small) - 8
        self.end()

    def dictionary(self, tables):
        pages = [
            ("Адреса и магазины", "", "country region settlement street",
             "", "house apartment shop"),
            ("Клиенты, сотрудники и бонусы", "", "employee contact",
             "", "job_position client bonus_operation"),
            ("Продажа, оплата и возврат", "", "receipt cash_operation",
             "", "receipt_item sale_return"),
            ("Ассортимент и поставщики", "", "supplier supplier_bank_account bank",
             "", "supplier_product product product_price"),
            ("Склад и закрытие периода", "Движения и остаток", "warehouse_type stock_operation",
             "Проведение и журнал", "period_close audit_log"),
        ]
        seen = set()
        for i, (title, left_label, left, right_label, right) in enumerate(pages):
            y = self.begin("Словарь данных", title)
            if i == 0:
                self.pdf.bookmarkPage("dictionary")
                self.pdf.addOutlineEntry("Словарь данных", "dictionary")
            top = self.paragraph(
                "Поля, ключи и явные индексы из 04_schema.sql. Правила FK указаны в порядке "
                "ON DELETE / ON UPDATE. Без пометки действует RESTRICT.",
                MARGIN, y, self.w - 2 * MARGIN, self.caption,
            ) - 22
            gap = 34
            col_width = (self.w - 2 * MARGIN - gap) / 2
            for col, (label, names) in enumerate(((left_label, left), (right_label, right))):
                x = MARGIN + col * (col_width + gap)
                y = top
                if label:
                    self.label(x, y, label, 15, "Bold", GRAY)
                    y -= 27
                for name in names.split():
                    if name in seen:
                        raise ValueError(f"Дублируется таблица {name}.")
                    seen.add(name)
                    table, notes = self.table_elements(name, tables[name], col_width)
                    _, height = table.wrap(col_width, self.h)
                    notes_height = sum(p.wrap(col_width, self.h)[1] + 1 for p in notes)
                    if y - height - notes_height - 29 < BOTTOM:
                        raise ValueError(f"Таблица {name} не умещается на странице {self.page}.")
                    self.label(x, y, name, 16, "Mono")
                    self.label(x, y - 16, TITLES[name], 12, "Body", GRAY)
                    y -= 25
                    table.drawOn(self.pdf, x, y - height)
                    y -= height + 4
                    for note in notes:
                        _, n_height = note.wrap(col_width, self.h)
                        note.drawOn(self.pdf, x, y - n_height)
                        y -= n_height + 1
                    y -= 15
            self.end()
        if seen != set(tables):
            raise ValueError(f"В словаре пропущены таблицы: {set(tables) - seen}.")

    def table_elements(self, name, table, width):
        rows = [[Paragraph(f"<b>{txt}</b>", self.cell) for txt in ("Поле", "Тип", "Ключи / NULL", "Назначение и ссылки")]]
        unique_fields = {cols[0] for kind, _, cols in table.indexes if kind == "UNIQUE KEY" and len(cols) == 1}
        for col in table.columns:
            refs = [(fk, fk.columns.index(col.name)) for fk in table.foreign if col.name in fk.columns]
            flags = [code for active, code in (
                (col.name in table.primary, "PK"),
                (bool(refs), "FK"),
                (col.name in unique_fields, "UQ"),
                (bool(re.search(r"\bNOT NULL\b", col.options)), "NN"),
                ("AUTO_INCREMENT" in col.options, "AI"),
            ) if active]
            if "NN" not in flags:
                flags.append("NULL")
            description = []
            help_text = FIELD_HELP.get((name, col.name), col.comment)
            if help_text and (help_text != "Первичный ключ" or not refs):
                description.append(escape(help_text))
            for fk, index in refs:
                target = fk.parent + "." + fk.target[index]
                description.append("→ " + mono(target))
                if (fk.delete_rule, fk.update_rule) != ("RESTRICT", "RESTRICT"):
                    description.append(mono(fk.delete_rule + " / " + fk.update_rule))
            default = re.search(r"\bDEFAULT (\S+)", col.options)
            if default and default[1] != "NULL":
                description.append("По умолчанию " + mono(default[1]))
            type_text = mono(col.sql_type)
            if "CHARACTER SET ascii" in col.options:
                type_text += "<br/>" + mono("ascii / ascii_bin")
            rows.append([
                Paragraph(mono(col.name), self.cell),
                Paragraph(type_text, self.cell),
                Paragraph(" / ".join(flags), self.cell),
                Paragraph("<br/>".join(description), self.cell),
            ])
        col_widths = [172, 85, 78, width - 335]
        result = Table(rows, colWidths=col_widths, hAlign="LEFT")
        result.setStyle(TableStyle([
            ("BACKGROUND", (0, 0), (-1, 0), PALE),
            ("LINEBELOW", (0, 0), (-1, -1), 0.3, RULE),
            ("VALIGN", (0, 0), (-1, -1), "TOP"),
            ("LEFTPADDING", (0, 0), (-1, -1), 5),
            ("RIGHTPADDING", (0, 0), (-1, -1), 5),
            ("TOPPADDING", (0, 0), (-1, -1), 1.5),
            ("BOTTOMPADDING", (0, 0), (-1, -1), 1.5),
        ]))
        notes = []
        if len(table.primary) > 1:
            notes.append(Paragraph(mono("PRIMARY KEY (" + ", ".join(table.primary) + ")"), self.note))
        for kind, idx, cols in table.indexes:
            notes.append(Paragraph(mono(f"{kind} {idx} ({', '.join(cols)})"), self.note))
        for constraint, test in table.checks:
            notes.append(Paragraph(mono(constraint + " " + test), self.note))
        return result, notes


def mx_bounds(path):
    doc = ElementTree.parse(path)
    result = {}
    for shape in doc.findall(".//mxCell"):
        if shape.get("parent") != "1" or shape.get("vertex") != "1":
            continue
        geometry = shape.find("mxGeometry")
        x, y, w, h = (float(geometry.get(key)) for key in ("x", "y", "width", "height"))
        result[shape.get("id")] = x, y, x + w, y + h
    return result


def concept_crops(source, drawing):
    bounds = mx_bounds(drawing)
    seen = set()
    for title, rect, caption, vertical in CONCEPT_DETAIL:
        l, t, r, b = rect
        inside = set()
        for name, (x, y, xx, yy) in bounds.items():
            overlap = max(l, x) < min(r, xx) and max(t, y) < min(b, yy)
            if overlap:
                if not (l <= x and t <= y and r >= xx and b >= yy):
                    raise ValueError(f"Граница инфологического фрагмента {title} пересекает {name}.")
                inside.add(name)
        if not inside or seen.intersection(inside):
            raise ValueError(f"Неполный или дублирующийся фрагмент {title}.")
        seen.update(inside)
        # Coordinate transform of the canonical draw.io export (scale 3, 3 px border).
        crop = (
            max(0, floor(3 * l - 19)),
            max(0, floor(3 * t - 73)),
            min(source.width, ceil(3 * r - 19)),
            min(source.height, ceil(3 * b - 73)),
        )
        yield title, source.crop(crop), caption, vertical
    if seen != set(bounds):
        raise ValueError(f"В PDF пропущены сущности: {set(bounds) - seen}.")


def build(root, output):
    sources = root / "ER_sources"
    shots = sources / "diagram_screenshots"
    tables = read_schema(root / "04_schema.sql")
    document = Document(output)
    document.contents(tables, (
        ("infological", "Инфологическая модель", 2, "Сущности, атрибуты и отношения предметной области."),
        ("datalogical", "Даталогическая модель", 8, "Целая EER-диаграмма и пять детальных кадров."),
        ("dictionary", "Словарь данных", 14, "Типы, ключи и ограничения по таблицам."),
    ))
    with Image.open(shots / "infological_full.png") as original:
        if original.size != (4082, 3595):
            raise ValueError("Обновите координаты вырезок для нового размера экспорта draw.io.")
        document.figure(
            "Инфологическая модель", "Сущности и отношения",
            "Общий вид модели предметной области. Детальные кадры на следующих страницах читаются в едином масштабе.",
            original, anchor="infological", vertical=True,
        )
        for title, crop, caption, vertical in concept_crops(original, sources / "Инфологическая_модель.drawio"):
            document.figure("Инфологическая модель", title, caption, crop, vertical=vertical, factor=0.402)
    with Image.open(shots / "datalogical_full.png") as original:
        document.figure(
            "Даталогическая модель", "EER-диаграмма wine_retail",
            "Общий вид модели MySQL Workbench. На следующих страницах показаны пять участков той же диаграммы.",
            original, anchor="datalogical",
        )
    data_notes = {
        3: (
            "Цена, скидка и итог в строке — снимок на момент продажи. Итог чека и сумма оплаты хранятся отдельно: "
            "это разные учётные факты, которые можно сверить, не подменяя один другим.",
            "У оформленного чека минимум одна позиция. Непустую корзину проверяет sp_create_sale, "
            "а внешний ключ связывает каждую позицию с существующим чеком.",
        ),
        4: (
            "Товар, магазин и склад есть у любого движения, включая поставку без чека. Для расхода и возврата "
            "эти значения дублируют данные исходной продажи ради единого расчёта остатка; T2 сверяет их со строкой.",
        ),
        5: (
            "PREVIEW сохраняет запуск и диагностику, но не закрывает чеки. POST проводит только согласованные чеки. "
            "Расходящиеся суммы фиксируются в журнале без изменения сумм, склада или бонусов.",
        ),
    }
    for i, ((title, _), (caption, vertical)) in enumerate(zip(GROUPS, DATA_DETAIL), 1):
        with Image.open(shots / f"datalogical_part_{i:02}.png") as crop:
            document.figure(
                "Даталогическая модель", title, caption, crop, vertical=vertical, factor=0.84,
                notes=data_notes.get(i, ()),
            )
    if document.page != 13:
        raise ValueError("Обновите номера страниц в оглавлении.")
    document.dictionary(tables)
    document.pdf.save()
    print(f"{document.page} pages, {len(tables)} tables and {sum(len(t.columns) for t in tables.values())} columns.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-root", type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--fonts", type=Path, default=Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts")
    args = parser.parse_args()
    register_fonts(args.fonts)
    build(args.project_root, args.output or args.project_root / "03_er.pdf")


if __name__ == "__main__":
    main()

