"""Двухпроходный ассемблер для 16-разрядного ядра SoC09."""
from pathlib import Path
import re
import sys

# Индекс мнемоники совпадает с четырёхбитным кодом операции в rtl/cpu.v.
OPS = "ADD SUB AND OR XOR NOT ADDI LOAD STORE BEQ BNE BLT JUMP LI RAY_CAST SHIFT".split()


def number(s, bits, signed=False):
    """Проверить диапазон и вернуть младшие bits разрядов числа."""
    # Основание 0 допускает десятичные числа и префиксы 0x и 0b.
    v = int(s, 0)
    if not -(1 << (bits-1)) * signed <= v < (1 << (bits-signed)):
        raise ValueError(f"{s} outside {bits}-bit range")
    # Маска даёт дополнительный код отрицательного операнда нужной ширины.
    return v & ((1 << bits)-1)


def reg(s):
    """Преобразовать имя R0…R7 в номер трёхбитного поля."""
    if not re.fullmatch("R[0-7]", s):
        raise ValueError("bad register " + s)
    return int(s[1])


def encode(tokens, pc, labels):
    """Собрать одно слово ROM по адресу pc, используя адреса меток."""
    op, *a = tokens
    n = OPS.index(op)
    count = 1 if n == 12 else 2 if n in (5,13,14) else 3
    if len(a) != count:
        raise ValueError(f"{op} expects {count} operands")
    # JUMP занимает все 12 младших битов абсолютным адресом.
    if n == 12:
        return 0xc000 | number(str(labels.get(a[0], a[0])), 12)
    # Общие поля форматов R, I и L: op[15:12] и rd[11:9].
    w = n << 12 | reg(a[0]) << 9
    if n == 13:
        return w | number(a[1], 9, True)
    # После разбора LOAD R3, 1(R2) даёт операнды R3, 1, R2.
    # В машинном слове сначала идёт база R2, за ней смещение 1.
    if n in (7,8):
        return w | reg(a[2]) << 6 | number(a[1], 6, True)
    w |= reg(a[1]) << 6
    # NOT и RAY_CAST читают один регистр. Поле rs2 остаётся нулевым.
    if n in (5,14):
        return w
    if n in (6,9,10,11):
        # Для перехода по метке вычисляем сдвиг от следующей команды.
        # Числовой операнд уже задаёт смещение. ADDI принимает константу.
        val = labels[a[2]]-pc-1 if n != 6 and a[2] in labels else a[2]
        return w | number(str(val), 6, True)
    # Формат R: rs2 занимает биты 5…3, младшие три бита равны нулю.
    return w | reg(a[2]) << 3


def assemble(source):
    """Вернуть список слов ROM и словарь начальных данных по адресам."""
    # Проход 1. Только команды увеличивают адрес ROM. Директива .data
    # заполняет RAM или карту и не занимает место в потоке команд.
    labels, code, data = {}, [], {}
    for line, raw in enumerate(source.splitlines(), 1):
        try:
            s = re.split(r";|#|//", raw)[0].strip().upper()
            if ":" in s:
                name, s = s.split(":", 1)
                if not re.fullmatch("[A-Z_][A-Z_0-9]*", name) or name in labels:
                    raise ValueError("bad or repeated label " + name)
                labels[name] = len(code)
            t = re.sub(r"[(),]", " ", s).split()
            if not t:
                continue
            if t[0] == ".DATA":
                if len(t) < 3:
                    raise ValueError(".data address value ...")
                for i, word in enumerate(t[2:], int(t[1], 0)):
                    if i in data or not (0 <= i < 256 or 0xff20 <= i <= 0xff27):
                        raise ValueError("invalid or duplicate data address")
                    data[i] = number(word, 16, word.startswith("-"))
            else:
                if len(code) == 4096:
                    raise ValueError("ROM full")
                code.append((line, t))
        except ValueError as e:
            raise ValueError(f"line {line}: {e}") from e
    # Проход 2. Теперь известны и метки, объявленные после переходов.
    # Сохраняем исходную нумерацию строк для диагностики ошибок.
    words = []
    for pc, (line, t) in enumerate(code):
        try:
            words.append(encode(t, pc, labels))
        except ValueError as e:
            raise ValueError(f"line {line}: {e}") from e
    return words, data


def build(path):
    """Записать ROM в двух форматах, а RAM и карту в двоичном виде."""
    words, data = assemble(path.read_text(encoding="utf-8-sig"))
    Path("images").mkdir(exist_ok=True)
    def save(ext, values, fmt):
        Path(f"images/{path.stem}.{ext}").write_text(
            "".join(format(x, fmt)+"\n" for x in values), encoding="ascii", newline="\n")
    save("hex", words, "04X")
    save("bin", words, "016b")
    # Файлы данных содержат все адреса по порядку, включая пустые слова.
    save("ram", [data.get(i, 0) for i in range(256)], "016b")
    save("map", [data.get(i, 0) for i in range(0xff20,0xff28)], "016b")
    print(path, len(words), "words")


if __name__ == "__main__":
    for path in map(Path, sys.argv[1:] or sorted(Path("programs").glob("*.asm"))):
        build(path)
