"""Редактируемый источник локальной TO-BE схемы (текст и координаты в render).

Python 3 + ReportLab. Запуск: python render_checkout_to_be.py [выход.pdf]
По умолчанию PDF сохраняется рядом с неизменённым AS-IS в папке 02_models.
Если системных шрифтов нет, укажите папку с Arial/Consolas или DejaVu: --fonts.
"""

import argparse
import math
import os
from pathlib import Path
from urllib.parse import quote

from reportlab.lib.colors import HexColor
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen.canvas import Canvas

W, H = 1550, 847
INK, MUTED, FLOW = '#173247', '#385a70', '#45667a'
TEAL, RED, OCHRE = '#00665b', '#9f2940', '#86510b'
WHITE, PALE, SYSTEM = '#ffffff', '#f4f8fa', '#eaf3f6'
GREEN_BG, RED_BG, GOLD_BG = '#e7f4ef', '#fceef0', '#fff6e3'
BORDER, LANE_BORDER, ROLE_BG = '#7896a7', '#abc3d0', '#e2edf2'
REG, BOLD, CODE = 'Process', 'ProcessBold', 'ProcessCode'


def register_fonts(extra):
    paths = [extra, Path(os.getenv('WINDIR', 'C:/Windows')) / 'Fonts',
             Path('/usr/share/fonts/truetype/dejavu')]
    families = [('arial.ttf', 'arialbd.ttf', 'consola.ttf'),
                ('DejaVuSans.ttf', 'DejaVuSans-Bold.ttf', 'DejaVuSansMono.ttf')]
    for folder in filter(None, paths):
        for files in families:
            if all((folder / f).is_file() for f in files):
                for name, file in zip((REG, BOLD, CODE), files):
                    pdfmetrics.registerFont(TTFont(name, str(folder / file)))
                return
    raise SystemExit('Нужны Arial/Consolas или DejaVu Sans/Bold/Mono (укажите --fonts).')


def render(out):
    c = Canvas(str(out), pagesize=(W, H), pageCompression=1, invariant=1)
    c.setTitle('Кассовая продажа. Как должно быть (TO-BE)')
    c.setSubject('Продажа на кассе и сверка периода: шаг 4, локальная модель')

    def text(x, y, s, *, size=11, font=REG, color=INK, align='left', limit=None):
        width = pdfmetrics.stringWidth(s, font, size)
        if limit is not None and width > limit:
            # Allow for alternative font metrics, but reject labels that need rewording.
            assert limit / width >= 0.83, (s, width, limit)
            size *= limit / width
            width = limit
        left = x if align == 'left' else x - width / (2 if align == 'center' else 1)
        assert 0 <= left <= left + width <= W and size <= y <= H, (x, y, s)
        c.setFillColor(HexColor(color))
        c.setFont(font, size)
        c.drawString(left, H - y, s)
        return width

    def box(x, y, w, h, fill=WHITE, stroke=BORDER, r=0, thickness=1):
        c.setFillColor(HexColor(fill))
        c.setStrokeColor(HexColor(stroke))
        c.setLineWidth(thickness)
        if r:
            c.roundRect(x, H - y - h, w, h, r, stroke=1, fill=1)
        else:
            c.rect(x, H - y - h, w, h, stroke=1, fill=1)

    def path(points, color=FLOW, arrow=True, dashed=False, width=1.35):
        c.setStrokeColor(HexColor(color))
        c.setFillColor(HexColor(color))
        c.setLineWidth(width)
        c.setDash(4, 3) if dashed else c.setDash()
        p = c.beginPath()
        p.moveTo(points[0][0], H - points[0][1])
        for x, y in points[1:]:
            p.lineTo(x, H - y)
        c.drawPath(p)
        c.setDash()
        if arrow:
            x, y = points[-1]
            dx, dy = x - points[-2][0], y - points[-2][1]
            length = math.hypot(dx, dy)
            ux, uy = dx / length, dy / length
            p = c.beginPath()
            p.moveTo(x, H - y)
            for k in (-3.15, 3.15):
                p.lineTo(x - 7 * ux - k * uy, H - (y - 7 * uy + k * ux))
            p.close()
            c.drawPath(p, stroke=0, fill=1)

    def event(x, y, *, end=False, fail=False):
        c.setStrokeColor(HexColor(RED if fail else TEAL))
        c.setFillColor(HexColor(RED_BG if fail else GREEN_BG))
        c.setLineWidth(2.35 if end else 1.35)
        c.circle(x, H - y, 9.5, stroke=1, fill=1)

    def gate(x, y, r=14):
        c.setStrokeColor(HexColor(OCHRE))
        c.setFillColor(HexColor(GOLD_BG))
        c.setLineWidth(1.2)
        p = c.beginPath()
        p.moveTo(x, H - (y - r))
        for a, b in ((x + r, y), (x, y + r), (x - r, y)):
            p.lineTo(a, H - b)
        p.close()
        c.drawPath(p, stroke=1, fill=1)
        path([(x - 3.6, y - 3.6), (x + 3.6, y + 3.6)], OCHRE, arrow=False)
        path([(x - 3.6, y + 3.6), (x + 3.6, y - 3.6)], OCHRE, arrow=False)

    def lane(top, bot, label, fill=PALE):
        box(24, top, W - 48, bot - top, fill, LANE_BORDER)
        box(24, top, 119, bot - top, ROLE_BG, LANE_BORDER)
        for i, line in enumerate(label):
            dy = (i - (len(label) - 1) / 2) * 18
            text(83.5, (top + bot) / 2 + 5 + dy, line, size=13, font=BOLD, align='center')

    def task(x, y, w, h, title, rows=(), *, kind='regular'):
        fill, stroke = {'regular': (WHITE, BORDER), 'sql': (GREEN_BG, TEAL),
                        'exception': (RED_BG, RED)}[kind]
        box(x, y, w, h, fill, stroke, r=7)
        text(x + 11, y + 18, title, size=12, font=BOLD, limit=w - 22)
        for dy, s, font, size in rows:
            text(x + 11, y + dy, s, font=font, size=size, limit=w - 22)

    def label(x, y, s, *, fail=False, center=False, bold=False):
        text(x, y, s, size=10.4, font=BOLD if bold else REG,
             color=RED if fail else MUTED, align='center' if center else 'left')

    def trace(x, code, title, before, after):
        y, w = 673, 367
        box(x, y, w, 101, PALE, LANE_BORDER, r=8)
        text(x + 13, y + 22, code, font=BOLD, color=TEAL, size=11.2)
        text(x + 66, y + 22, title, font=BOLD, size=13, limit=w - 79)
        text(x + 13, y + 43, 'До: ' + before, size=11.1, limit=w - 26)
        for i, line in enumerate(after):
            text(x + 13, y + 64 + i * 15, ('После: ' if i == 0 else '') + line,
                 size=11.1, limit=w - 26)

    # Заголовок и ссылка на неизменённую локальную модель AS-IS.
    text(28, 41, 'Кассовая продажа. Как должно быть', size=29, font=BOLD)
    text(30, 65, 'Шаг 4 · TO-BE · Продажа в магазине сети и сверка учётных записей', size=13.2, color=MUTED)
    link_label = 'Открыть AS-IS: Кассовая продажа по шагам'
    width = text(1518, 39, link_label, size=12, font=BOLD, color=TEAL, align='right')
    c.linkURL(quote('Кассовая продажа по шагам.pdf'), (1518 - width, H - 43, 1518, H - 26))
    gate(1356, 62, r=9)
    text(1373, 66, 'Один из вариантов', size=11)

    lane(84, 286, ('Продавец-', 'кассир'))
    lane(286, 495, ('Кассовая', 'программа / БД'), SYSTEM)
    lane(495, 631, ('Бухгалтерия',))

    # Сначала потоки, затем узлы. Координаты отсчитываются от верхнего левого угла.
    path([(187.5, 147), (209, 147)])
    path([(369, 147), (386, 147)])
    path([(400, 161), (400, 220.5)], RED)
    path([(414, 147), (429, 147), (429, 345), (449, 345)])
    path([(627, 345), (651, 345)])
    path([(679, 345), (709, 345)])
    path([(889, 345), (901, 345)])
    path([(665, 359), (665, 419), (915, 419), (915, 359)])
    path([(929, 345), (945, 345), (945, 180)])
    path([(1091, 147), (1110, 147), (1110, 307)])
    path([(1182, 377), (1208, 377)])
    path([(1236, 377), (1258, 377), (1258, 180)])
    path([(1222, 391), (1222, 456), (1280.5, 456)], RED)
    path([(1382, 147), (1407, 147)])
    path([(1435, 147), (1481.5, 147)])
    path([(1421, 161), (1421, 208)], RED)
    path([(1476, 242), (1489.5, 242)], RED)

    # Продажа: действия кассира и независимое оборудование.
    event(178, 147)
    label(178, 173, 'Покупатель', center=True)
    label(178, 186, 'у кассы', center=True)
    task(209, 114, 160, 66, 'Принять товар', [
        (35, 'Сканировать штрихкод', REG, 10.7),
        (51, 'Возраст и правила продажи', REG, 10.3)])
    gate(400, 147)
    label(400, 109, 'Продажа разрешена?', center=True, bold=True)
    label(438, 141, 'Да')
    label(374, 196, 'Нет', fail=True)
    event(400, 230, end=True, fail=True)
    label(375, 253, 'Отказать в продаже', fail=True, center=True)
    task(913, 114, 178, 66, 'Согласовать корзину', [
        (36, 'Уточнить количество и скидку,', REG, 10.6),
        (51, 'согласовать сумму покупки', REG, 10.6)])
    task(1191, 114, 191, 66, 'Оплата и фискализация', [
        (36, 'Сверить итог P2 до оплаты;', REG, 10.6),
        (51, 'новую сумму согласовать заново', REG, 10.5)])
    gate(1421, 147)
    label(1421, 109, 'Оплата и чек подтверждены?', center=True, bold=True)
    label(1450, 136, 'Да')
    event(1491, 147, end=True)
    label(1491, 172, 'Товар и чек', center=True)
    label(1491, 185, 'выданы', center=True)
    label(1360, 196, 'Нет / отказ', fail=True)
    task(1291, 208, 185, 68, 'Не выдавать покупку', [
        (36, 'Сверить статусы БД,', REG, 10.7),
        (51, 'оплаты и фискального чека', REG, 10.7)], kind='exception')
    event(1499, 242, end=True, fail=True)

    # Раздельное чтение цены и локального остатка; карта не обязательна.
    task(449, 307, 178, 76, 'Узнать цену и остаток', [
        (35, 'product_price · цена на дату', CODE, 9.4),
        (50, 'stock_operation · остаток', CODE, 9.4),
        (64, 'по товару, магазину и виду склада', REG, 10.2)], kind='sql')
    gate(665, 345)
    label(665, 308, 'Есть карта?', center=True, bold=True)
    label(686, 334, 'Да')
    label(678, 410, 'Нет карты → без бонусов')
    task(709, 307, 180, 76, 'Найти карту по номеру', [
        (35, 'Q1 · client_card_contacts', CODE, 10),
        (50, 'Из client получить client_id;', REG, 10.4),
        (64, 'нет совпадения → без бонусов', REG, 10.4)], kind='sql')
    gate(915, 345)

    # Одна транзакция БД; при вставке расхода T2 проверяет остаток ещё раз.
    task(957, 307, 225, 160, 'Провести продажу в БД', [
        (35, 'P2 · sp_create_sale', CODE, 11),
        (53, 'p_items: JSON; p_client_id: NULL', CODE, 9.8),
        (68, 'при продаже без карты. P2 выбирает', REG, 10.7),
        (83, 'цену и проверяет скидку при записи.', REG, 10.7),
        (103, 'T2 · trg_stock_guard_bi', CODE, 11),
        (119, 'При INSERT в stock_operation:', REG, 10.7),
        (133, 'контроль остатка выбранного склада.', REG, 10.7),
        (150, 'Атомарно: чек, расход, касса, бонусы*', BOLD, 10.4)], kind='sql')
    label(963, 483, '* Бонусы при наличии карты и положительном начислении.')
    gate(1222, 377)
    label(1270, 350, 'БД провела чек?', bold=True)
    label(1270, 373, 'Да · номер чека и итог P2')
    label(1234, 423, 'Нет', fail=True)
    event(1290, 456, end=True, fail=True)
    label(1306, 452, 'Отказ БД: не брать оплату', fail=True, bold=True)
    label(1306, 468, 'При списании — сверка / отмена')

    # Вторая стартовая точка: бухгалтер запускает сверку по периоду, не по каждому чеку.
    path([(187.5, 565), (224, 565)])
    path([(464, 565), (501, 565)])
    path([(739, 565), (776, 565)])
    path([(1024, 565), (1054.5, 565)])
    path([(620, 602), (620, 616), (1140, 616), (1140, 601)], arrow=False, dashed=True)
    event(178, 565)
    label(178, 525, 'По окончании', center=True)
    label(178, 538, 'периода', center=True)
    task(224, 528, 240, 74, 'PREVIEW: проверить период', [
        (36, 'P3 · sp_close_period', CODE, 10.8),
        (55, 'Расхождения в audit_log; без привязки чеков', REG, 10.5)], kind='sql')
    task(501, 528, 238, 74, 'Разобрать расхождения', [
        (36, 'Сверить чек, учётный приход и расход;', REG, 10.6),
        (55, 'отдельно проверить внешние операции', REG, 10.6)])
    task(776, 528, 248, 74, 'POST: закрыть чистые чеки', [
        (36, 'P3 · sp_close_period', CODE, 10.8),
        (55, 'Привязать к закрытию; ошибки — в audit_log', REG, 10.6)], kind='sql')
    event(1064, 565, end=True)
    label(1064, 589, 'Закрытие', center=True)
    label(1064, 602, 'записано', center=True)
    task(1107, 508, 382, 93, 'Допустимая учётная правка суммы чека', [
        (36, 'T3 · trg_receipt_cash_au', CODE, 10.8),
        (53, 'До закрытия и без возврата. T3 меняет только внутренний', REG, 10.8),
        (68, 'приход, если он ещё равен прежней сумме чека.', REG, 10.8),
        (83, 'Ни P3, ни T3 не управляют внешней оплатой.', BOLD, 10.5)], kind='sql')

    # Прослеживаемость к тем же действиям в оригинальной схеме AS-IS (ссылка выше).
    text(27, 653, 'Какие проблемы AS-IS закрывает новая схема', size=16, font=BOLD)
    trace(24, 'BP-01', 'Остаток в магазине', '«Сверить остаток и ценник» по ведомости.', (
        'локальное чтение и контроль T2 при записи P2.',
        'Q3 — только сводка, не остаток склада для продажи.'))
    trace(402, 'BP-02', 'Товар и цена', '«Принять товар и записать артикул», найти цену вручную.', (
        'сканирование и чтение product_price; P2 заново',
        'выбирает цену на момент продажи.'))
    trace(780, 'BP-03', 'Чек, касса и склад', '«Выписать кассовый чек» и отдельно «Записать расход».', (
        'P2 связывает записи; P3 сверяет без автоматической',
        'перезаписи кассы; T3 — только при допустимой правке.'))
    trace(1158, 'BP-04', 'Карта покупателя', '«Уточнить карту покупателя» вручную.', (
        'Q1 ищет карту по её номеру; без карты или при',
        'отсутствии совпадения продажа идёт без бонусов.'))

    text(28, 795, 'Вне БД: возраст и требования к продаже алкоголя, расчёт на терминале и фискализация. Общей транзакции с БД нет.',
         size=11.3, font=BOLD)
    text(28, 812, 'Если успела только одна сторона: сначала сверить статусы. Подтверждённое списание отменить или вернуть один раз; неоплаченный учётный чек передать на сверку.',
         size=11.3)
    text(28, 830, 'Вне кассового потока: Q3 product_sales_summary — аналитика сети. T1 trg_product_normalize_bi срабатывает при создании карточки товара.',
         size=11.3, color=MUTED)
    c.showPage()
    c.save()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, nargs='?', default=Path(__file__).resolve().parents[1] / 'Кассовая продажа с учётом.pdf')
    parser.add_argument('--fonts', type=Path)
    args = parser.parse_args()
    register_fonts(args.fonts)
    render(args.output)
