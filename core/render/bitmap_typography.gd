class_name BitmapTypography
extends RefCounted

# Fonte bitmap proporcional 5x10 (caixa alta nas linhas 1..7, x-height 3..7,
# baseline na linha 7, descendentes em 8..9, diacriticos minusculos em 0..1,
# diacriticos maiusculos em top_rows [-2, -1]).
# 100% pura CPU, imutavel (const) e thread-safe para WorkerThreadPool.

const GLYPH_HEIGHT: int = 10
const CAP_TOP_ROW: int = 1
const X_HEIGHT_TOP_ROW: int = 3
const BASELINE_ROW: int = 7
const TRACKING_PX: int = 1
const SPACE_WIDTH_PX: int = 3
const DEFAULT_LINE_STEP_Y: int = 13

# Codificacao por linha: {"w": largura, "rows": [r0..r9]}, bit (w - 1 - gx) = coluna gx.
const BASE_GLYPHS: Dictionary = {
	# --- Maiusculas latinas (rows 1..7) ---
	"A": {"w": 5, "rows": [0, 14, 17, 17, 31, 17, 17, 17, 0, 0]},
	"B": {"w": 5, "rows": [0, 30, 17, 17, 30, 17, 17, 30, 0, 0]},
	"C": {"w": 4, "rows": [0, 7, 8, 8, 8, 8, 8, 7, 0, 0]},
	"D": {"w": 5, "rows": [0, 28, 18, 17, 17, 17, 18, 28, 0, 0]},
	"E": {"w": 4, "rows": [0, 15, 8, 8, 14, 8, 8, 15, 0, 0]},
	"F": {"w": 4, "rows": [0, 15, 8, 8, 14, 8, 8, 8, 0, 0]},
	"G": {"w": 5, "rows": [0, 14, 17, 16, 23, 17, 17, 14, 0, 0]},
	"H": {"w": 5, "rows": [0, 17, 17, 17, 31, 17, 17, 17, 0, 0]},
	"I": {"w": 3, "rows": [0, 7, 2, 2, 2, 2, 2, 7, 0, 0]},
	"J": {"w": 4, "rows": [0, 3, 1, 1, 1, 9, 9, 6, 0, 0]},
	"K": {"w": 5, "rows": [0, 17, 18, 20, 24, 20, 18, 17, 0, 0]},
	"L": {"w": 4, "rows": [0, 8, 8, 8, 8, 8, 8, 15, 0, 0]},
	"M": {"w": 5, "rows": [0, 17, 27, 21, 21, 17, 17, 17, 0, 0]},
	"N": {"w": 5, "rows": [0, 17, 25, 21, 19, 17, 17, 17, 0, 0]},
	"O": {"w": 5, "rows": [0, 14, 17, 17, 17, 17, 17, 14, 0, 0]},
	"P": {"w": 4, "rows": [0, 14, 9, 9, 14, 8, 8, 8, 0, 0]},
	"Q": {"w": 5, "rows": [0, 14, 17, 17, 17, 21, 18, 13, 0, 0]},
	"R": {"w": 5, "rows": [0, 30, 17, 17, 30, 20, 18, 17, 0, 0]},
	"S": {"w": 4, "rows": [0, 7, 8, 8, 6, 1, 1, 14, 0, 0]},
	"T": {"w": 5, "rows": [0, 31, 4, 4, 4, 4, 4, 4, 0, 0]},
	"U": {"w": 5, "rows": [0, 17, 17, 17, 17, 17, 17, 14, 0, 0]},
	"V": {"w": 5, "rows": [0, 17, 17, 17, 17, 10, 10, 4, 0, 0]},
	"W": {"w": 5, "rows": [0, 17, 17, 17, 21, 21, 27, 17, 0, 0]},
	"X": {"w": 5, "rows": [0, 17, 17, 10, 4, 10, 17, 17, 0, 0]},
	"Y": {"w": 5, "rows": [0, 17, 17, 10, 4, 4, 4, 4, 0, 0]},
	"Z": {"w": 4, "rows": [0, 15, 1, 2, 4, 8, 8, 15, 0, 0]},

	# --- Minusculas latinas (x-height 3..7, ascendentes 1..2, descendentes 8..9) ---
	"a": {"w": 4, "rows": [0, 0, 0, 14, 1, 15, 9, 15, 0, 0]},
	"b": {"w": 4, "rows": [0, 8, 8, 14, 9, 9, 9, 14, 0, 0]},
	"c": {"w": 4, "rows": [0, 0, 0, 7, 8, 8, 8, 7, 0, 0]},
	"d": {"w": 4, "rows": [0, 1, 1, 7, 9, 9, 9, 7, 0, 0]},
	"e": {"w": 4, "rows": [0, 0, 0, 6, 9, 15, 8, 7, 0, 0]},
	"f": {"w": 3, "rows": [0, 3, 4, 7, 4, 4, 4, 4, 0, 0]},
	"g": {"w": 4, "rows": [0, 0, 0, 7, 9, 9, 7, 1, 9, 6]},
	"h": {"w": 4, "rows": [0, 8, 8, 14, 9, 9, 9, 9, 0, 0]},
	"i": {"w": 1, "rows": [0, 1, 0, 1, 1, 1, 1, 1, 0, 0]},
	"ı": {"w": 1, "rows": [0, 0, 0, 1, 1, 1, 1, 1, 0, 0]},
	"j": {"w": 2, "rows": [0, 1, 0, 1, 1, 1, 1, 1, 1, 2]},
	"k": {"w": 4, "rows": [0, 8, 8, 9, 10, 12, 10, 9, 0, 0]},
	"l": {"w": 2, "rows": [0, 2, 2, 2, 2, 2, 2, 1, 0, 0]},
	"m": {"w": 5, "rows": [0, 0, 0, 26, 21, 21, 17, 17, 0, 0]},
	"n": {"w": 4, "rows": [0, 0, 0, 14, 9, 9, 9, 9, 0, 0]},
	"o": {"w": 4, "rows": [0, 0, 0, 6, 9, 9, 9, 6, 0, 0]},
	"p": {"w": 4, "rows": [0, 0, 0, 14, 9, 9, 14, 8, 8, 8]},
	"q": {"w": 4, "rows": [0, 0, 0, 7, 9, 9, 7, 1, 1, 1]},
	"r": {"w": 3, "rows": [0, 0, 0, 5, 6, 4, 4, 4, 0, 0]},
	"s": {"w": 4, "rows": [0, 0, 0, 7, 8, 6, 1, 14, 0, 0]},
	"t": {"w": 3, "rows": [0, 2, 2, 7, 2, 2, 2, 1, 0, 0]},
	"u": {"w": 4, "rows": [0, 0, 0, 9, 9, 9, 9, 7, 0, 0]},
	"v": {"w": 4, "rows": [0, 0, 0, 9, 9, 9, 6, 6, 0, 0]},
	"w": {"w": 5, "rows": [0, 0, 0, 17, 17, 21, 21, 10, 0, 0]},
	"x": {"w": 4, "rows": [0, 0, 0, 9, 6, 6, 9, 9, 0, 0]},
	"y": {"w": 4, "rows": [0, 0, 0, 9, 9, 9, 7, 1, 9, 6]},
	"z": {"w": 4, "rows": [0, 0, 0, 15, 2, 4, 8, 15, 0, 0]},

	# --- Especiais latinos ---
	"ß": {"w": 4, "rows": [0, 6, 9, 10, 9, 9, 10, 8, 0, 0]},
	"ẞ": {"w": 5, "rows": [0, 14, 17, 17, 14, 17, 17, 22, 0, 0]},
	"Ø": {"w": 5, "rows": [0, 15, 19, 21, 21, 21, 25, 30, 0, 0]},
	"ø": {"w": 4, "rows": [0, 0, 0, 7, 11, 13, 10, 14, 0, 0]},
	"œ": {"w": 6, "rows": [0, 0, 0, 27, 37, 39, 36, 27, 0, 0]},
	"Œ": {"w": 6, "rows": [0, 31, 36, 36, 39, 36, 36, 31, 0, 0]},
	"æ": {"w": 6, "rows": [0, 0, 0, 54, 9, 31, 40, 27, 0, 0]},
	"Æ": {"w": 6, "rows": [0, 31, 36, 36, 63, 36, 36, 39, 0, 0]},
	"ª": {"w": 3, "rows": [0, 6, 1, 7, 5, 7, 0, 7, 0, 0]},
	"º": {"w": 3, "rows": [0, 2, 5, 5, 2, 0, 0, 7, 0, 0]},

	# --- Digitos (rows 1..7) ---
	"0": {"w": 4, "rows": [0, 6, 9, 11, 13, 9, 9, 6, 0, 0]},
	"1": {"w": 3, "rows": [0, 2, 6, 2, 2, 2, 2, 7, 0, 0]},
	"2": {"w": 4, "rows": [0, 6, 9, 1, 2, 4, 8, 15, 0, 0]},
	"3": {"w": 4, "rows": [0, 14, 1, 1, 6, 1, 1, 14, 0, 0]},
	"4": {"w": 4, "rows": [0, 2, 6, 10, 15, 2, 2, 2, 0, 0]},
	"5": {"w": 4, "rows": [0, 15, 8, 14, 1, 1, 9, 6, 0, 0]},
	"6": {"w": 4, "rows": [0, 6, 8, 14, 9, 9, 9, 6, 0, 0]},
	"7": {"w": 4, "rows": [0, 15, 1, 2, 2, 4, 4, 4, 0, 0]},
	"8": {"w": 4, "rows": [0, 6, 9, 9, 6, 9, 9, 6, 0, 0]},
	"9": {"w": 4, "rows": [0, 6, 9, 9, 7, 1, 1, 6, 0, 0]},

	# --- Pontuacao e simbolos ---
	" ": {"w": 3, "rows": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]},
	".": {"w": 1, "rows": [0, 0, 0, 0, 0, 0, 0, 1, 0, 0]},
	",": {"w": 2, "rows": [0, 0, 0, 0, 0, 0, 1, 1, 2, 0]},
	":": {"w": 1, "rows": [0, 0, 0, 1, 0, 0, 1, 0, 0, 0]},
	";": {"w": 2, "rows": [0, 0, 0, 1, 0, 0, 1, 1, 2, 0]},
	"!": {"w": 1, "rows": [0, 1, 1, 1, 1, 1, 0, 1, 0, 0]},
	"?": {"w": 4, "rows": [0, 6, 9, 1, 2, 4, 0, 4, 0, 0]},
	"¡": {"w": 1, "rows": [0, 1, 0, 1, 1, 1, 1, 1, 0, 0]},
	"¿": {"w": 4, "rows": [0, 2, 0, 2, 4, 8, 9, 6, 0, 0]},
	"-": {"w": 3, "rows": [0, 0, 0, 0, 7, 0, 0, 0, 0, 0]},
	"–": {"w": 4, "rows": [0, 0, 0, 0, 15, 0, 0, 0, 0, 0]},
	"—": {"w": 5, "rows": [0, 0, 0, 0, 31, 0, 0, 0, 0, 0]},
	"'": {"w": 1, "rows": [0, 1, 1, 0, 0, 0, 0, 0, 0, 0]},
	"`": {"w": 2, "rows": [0, 2, 1, 0, 0, 0, 0, 0, 0, 0]},
	"\"": {"w": 3, "rows": [0, 5, 5, 0, 0, 0, 0, 0, 0, 0]},
	"„": {"w": 3, "rows": [0, 0, 0, 0, 0, 0, 5, 5, 2, 0]},
	"(": {"w": 2, "rows": [0, 1, 2, 2, 2, 2, 2, 1, 0, 0]},
	")": {"w": 2, "rows": [0, 2, 1, 1, 1, 1, 1, 2, 0, 0]},
	"[": {"w": 2, "rows": [0, 3, 2, 2, 2, 2, 2, 3, 0, 0]},
	"]": {"w": 2, "rows": [0, 3, 1, 1, 1, 1, 1, 3, 0, 0]},
	"{": {"w": 3, "rows": [0, 1, 2, 2, 4, 2, 2, 1, 0, 0]},
	"}": {"w": 3, "rows": [0, 4, 2, 2, 1, 2, 2, 4, 0, 0]},
	"/": {"w": 4, "rows": [0, 1, 1, 2, 2, 4, 8, 8, 0, 0]},
	"\\": {"w": 4, "rows": [0, 8, 8, 4, 4, 2, 1, 1, 0, 0]},
	"|": {"w": 1, "rows": [0, 1, 1, 1, 1, 1, 1, 1, 0, 0]},
	"«": {"w": 5, "rows": [0, 0, 0, 9, 18, 9, 0, 0, 0, 0]},
	"»": {"w": 5, "rows": [0, 0, 0, 18, 9, 18, 0, 0, 0, 0]},
	"…": {"w": 5, "rows": [0, 0, 0, 0, 0, 0, 0, 21, 0, 0]},
	"%": {"w": 5, "rows": [0, 25, 26, 2, 4, 8, 11, 19, 0, 0]},
	"·": {"w": 2, "rows": [0, 0, 0, 0, 3, 3, 0, 0, 0, 0]},
	"•": {"w": 3, "rows": [0, 0, 0, 2, 7, 2, 0, 0, 0, 0]},
	"°": {"w": 3, "rows": [0, 2, 5, 2, 0, 0, 0, 0, 0, 0]},
	"*": {"w": 5, "rows": [0, 0, 4, 21, 14, 21, 4, 0, 0, 0]},
	"+": {"w": 5, "rows": [0, 0, 4, 4, 31, 4, 4, 0, 0, 0]},
	"=": {"w": 4, "rows": [0, 0, 0, 15, 0, 15, 0, 0, 0, 0]},
	"_": {"w": 4, "rows": [0, 0, 0, 0, 0, 0, 0, 0, 15, 0]},
	"#": {"w": 5, "rows": [0, 10, 10, 31, 10, 31, 10, 10, 0, 0]},
	"&": {"w": 5, "rows": [0, 12, 18, 20, 8, 21, 18, 13, 0, 0]},
	"@": {"w": 5, "rows": [0, 14, 17, 23, 21, 23, 16, 14, 0, 0]},
	"$": {"w": 5, "rows": [0, 14, 21, 20, 14, 5, 21, 14, 0, 0]},
	"<": {"w": 3, "rows": [0, 0, 1, 2, 4, 2, 1, 0, 0, 0]},
	">": {"w": 3, "rows": [0, 0, 4, 2, 1, 2, 4, 0, 0, 0]},
	"~": {"w": 5, "rows": [0, 0, 0, 9, 21, 2, 0, 0, 0, 0]},
	"^": {"w": 5, "rows": [0, 4, 10, 17, 0, 0, 0, 0, 0, 0]},
	"×": {"w": 5, "rows": [0, 0, 17, 10, 4, 10, 17, 0, 0, 0]},
	"№": {"w": 6, "rows": [0, 35, 53, 45, 37, 35, 34, 39, 0, 0]},
	"↑": {"w": 5, "rows": [0, 4, 14, 21, 4, 4, 4, 4, 0, 0]},
	"↓": {"w": 5, "rows": [0, 4, 4, 4, 4, 21, 14, 4, 0, 0]},
	"→": {"w": 5, "rows": [0, 0, 4, 2, 31, 2, 4, 0, 0, 0]},
	"←": {"w": 5, "rows": [0, 0, 4, 8, 31, 8, 4, 0, 0, 0]},

	# --- Cirilico maiusculo (ru / uk, rows 1..7, pernas de Д/Ц/Щ em 8) ---
	"А": {"w": 5, "rows": [0, 14, 17, 17, 31, 17, 17, 17, 0, 0]},
	"Б": {"w": 5, "rows": [0, 31, 16, 16, 30, 17, 17, 30, 0, 0]},
	"В": {"w": 5, "rows": [0, 30, 17, 17, 30, 17, 17, 30, 0, 0]},
	"Г": {"w": 4, "rows": [0, 15, 8, 8, 8, 8, 8, 8, 0, 0]},
	"Ґ": {"w": 5, "rows": [0, 1, 31, 16, 16, 16, 16, 16, 0, 0]},
	"Д": {"w": 5, "rows": [0, 14, 10, 10, 10, 10, 10, 31, 17, 0]},
	"Е": {"w": 4, "rows": [0, 15, 8, 8, 14, 8, 8, 15, 0, 0]},
	"Є": {"w": 4, "rows": [0, 7, 8, 8, 14, 8, 8, 7, 0, 0]},
	"Ж": {"w": 5, "rows": [0, 21, 21, 14, 4, 14, 21, 21, 0, 0]},
	"З": {"w": 4, "rows": [0, 14, 1, 1, 6, 1, 1, 14, 0, 0]},
	"И": {"w": 5, "rows": [0, 17, 17, 19, 21, 25, 17, 17, 0, 0]},
	"І": {"w": 3, "rows": [0, 7, 2, 2, 2, 2, 2, 7, 0, 0]},
	"К": {"w": 5, "rows": [0, 17, 18, 20, 24, 20, 18, 17, 0, 0]},
	"Л": {"w": 5, "rows": [0, 7, 9, 9, 9, 9, 9, 17, 0, 0]},
	"М": {"w": 5, "rows": [0, 17, 27, 21, 21, 17, 17, 17, 0, 0]},
	"Н": {"w": 5, "rows": [0, 17, 17, 17, 31, 17, 17, 17, 0, 0]},
	"О": {"w": 5, "rows": [0, 14, 17, 17, 17, 17, 17, 14, 0, 0]},
	"П": {"w": 5, "rows": [0, 31, 17, 17, 17, 17, 17, 17, 0, 0]},
	"Р": {"w": 4, "rows": [0, 14, 9, 9, 14, 8, 8, 8, 0, 0]},
	"С": {"w": 4, "rows": [0, 7, 8, 8, 8, 8, 8, 7, 0, 0]},
	"Т": {"w": 5, "rows": [0, 31, 4, 4, 4, 4, 4, 4, 0, 0]},
	"У": {"w": 5, "rows": [0, 17, 17, 17, 15, 1, 17, 14, 0, 0]},
	"Ф": {"w": 5, "rows": [0, 4, 14, 21, 21, 21, 14, 4, 0, 0]},
	"Х": {"w": 5, "rows": [0, 17, 17, 10, 4, 10, 17, 17, 0, 0]},
	"Ц": {"w": 5, "rows": [0, 18, 18, 18, 18, 18, 18, 31, 1, 0]},
	"Ч": {"w": 5, "rows": [0, 17, 17, 17, 15, 1, 1, 1, 0, 0]},
	"Ш": {"w": 5, "rows": [0, 21, 21, 21, 21, 21, 21, 31, 0, 0]},
	"Щ": {"w": 5, "rows": [0, 21, 21, 21, 21, 21, 21, 31, 1, 0]},
	"Ъ": {"w": 5, "rows": [0, 24, 8, 8, 14, 9, 9, 14, 0, 0]},
	"Ы": {"w": 5, "rows": [0, 17, 17, 17, 29, 21, 21, 29, 0, 0]},
	"Ь": {"w": 4, "rows": [0, 8, 8, 8, 14, 9, 9, 14, 0, 0]},
	"Э": {"w": 4, "rows": [0, 14, 1, 1, 7, 1, 1, 14, 0, 0]},
	"Ю": {"w": 5, "rows": [0, 18, 21, 21, 29, 21, 21, 18, 0, 0]},
	"Я": {"w": 5, "rows": [0, 15, 17, 17, 15, 5, 9, 17, 0, 0]},

	# --- Cirilico minusculo (ru / uk, x-height 3..7, descendentes 8..9) ---
	"а": {"w": 4, "rows": [0, 0, 0, 14, 1, 15, 9, 15, 0, 0]},
	"б": {"w": 4, "rows": [0, 3, 4, 14, 9, 9, 9, 6, 0, 0]},
	"в": {"w": 4, "rows": [0, 0, 0, 14, 9, 14, 9, 14, 0, 0]},
	"г": {"w": 3, "rows": [0, 0, 0, 7, 4, 4, 4, 4, 0, 0]},
	"ґ": {"w": 3, "rows": [0, 1, 1, 7, 4, 4, 4, 4, 0, 0]},
	"д": {"w": 4, "rows": [0, 0, 0, 6, 10, 10, 10, 15, 9, 0]},
	"е": {"w": 4, "rows": [0, 0, 0, 6, 9, 15, 8, 7, 0, 0]},
	"є": {"w": 4, "rows": [0, 0, 0, 7, 8, 14, 8, 7, 0, 0]},
	"ж": {"w": 5, "rows": [0, 0, 0, 21, 14, 4, 14, 21, 0, 0]},
	"з": {"w": 4, "rows": [0, 0, 0, 14, 1, 6, 1, 14, 0, 0]},
	"и": {"w": 4, "rows": [0, 0, 0, 9, 11, 13, 9, 9, 0, 0]},
	"і": {"w": 1, "rows": [0, 1, 0, 1, 1, 1, 1, 1, 0, 0]},
	"к": {"w": 4, "rows": [0, 0, 0, 9, 10, 12, 10, 9, 0, 0]},
	"л": {"w": 4, "rows": [0, 0, 0, 7, 5, 5, 5, 9, 0, 0]},
	"м": {"w": 5, "rows": [0, 0, 0, 17, 27, 21, 17, 17, 0, 0]},
	"н": {"w": 4, "rows": [0, 0, 0, 9, 9, 15, 9, 9, 0, 0]},
	"о": {"w": 4, "rows": [0, 0, 0, 6, 9, 9, 9, 6, 0, 0]},
	"п": {"w": 4, "rows": [0, 0, 0, 15, 9, 9, 9, 9, 0, 0]},
	"р": {"w": 4, "rows": [0, 0, 0, 14, 9, 9, 14, 8, 8, 8]},
	"с": {"w": 4, "rows": [0, 0, 0, 7, 8, 8, 8, 7, 0, 0]},
	"т": {"w": 5, "rows": [0, 0, 0, 31, 4, 4, 4, 4, 0, 0]},
	"у": {"w": 4, "rows": [0, 0, 0, 9, 9, 9, 7, 1, 9, 6]},
	"ф": {"w": 5, "rows": [0, 4, 4, 14, 21, 21, 14, 4, 4, 4]},
	"х": {"w": 4, "rows": [0, 0, 0, 9, 6, 6, 9, 9, 0, 0]},
	"ц": {"w": 4, "rows": [0, 0, 0, 9, 9, 9, 9, 15, 1, 0]},
	"ч": {"w": 4, "rows": [0, 0, 0, 9, 9, 7, 1, 1, 0, 0]},
	"ш": {"w": 5, "rows": [0, 0, 0, 21, 21, 21, 21, 31, 0, 0]},
	"щ": {"w": 5, "rows": [0, 0, 0, 21, 21, 21, 21, 31, 1, 0]},
	"ъ": {"w": 4, "rows": [0, 0, 0, 12, 4, 6, 5, 6, 0, 0]},
	"ы": {"w": 5, "rows": [0, 0, 0, 17, 17, 29, 21, 29, 0, 0]},
	"ь": {"w": 4, "rows": [0, 0, 0, 8, 8, 14, 9, 14, 0, 0]},
	"э": {"w": 4, "rows": [0, 0, 0, 14, 1, 7, 1, 14, 0, 0]},
	"ю": {"w": 5, "rows": [0, 0, 0, 18, 21, 29, 21, 18, 0, 0]},
	"я": {"w": 4, "rows": [0, 0, 0, 7, 9, 7, 5, 9, 0, 0]},
}

# Diacriticos componiveis: {"base": char_base, "mark": tipo, "upper": bool}
const DIACRITIC_MAP: Dictionary = {
	# Agudo
	"Á": {"base": "A", "mark": "acute", "upper": true},
	"É": {"base": "E", "mark": "acute", "upper": true},
	"Í": {"base": "I", "mark": "acute", "upper": true},
	"Ó": {"base": "O", "mark": "acute", "upper": true},
	"Ú": {"base": "U", "mark": "acute", "upper": true},
	"Ý": {"base": "Y", "mark": "acute", "upper": true},
	"Ć": {"base": "C", "mark": "acute", "upper": true},
	"Ń": {"base": "N", "mark": "acute", "upper": true},
	"Ś": {"base": "S", "mark": "acute", "upper": true},
	"Ź": {"base": "Z", "mark": "acute", "upper": true},
	"á": {"base": "a", "mark": "acute", "upper": false},
	"é": {"base": "e", "mark": "acute", "upper": false},
	"í": {"base": "ı", "mark": "acute", "upper": false},
	"ó": {"base": "o", "mark": "acute", "upper": false},
	"ú": {"base": "u", "mark": "acute", "upper": false},
	"ý": {"base": "y", "mark": "acute", "upper": false},
	"ć": {"base": "c", "mark": "acute", "upper": false},
	"ń": {"base": "n", "mark": "acute", "upper": false},
	"ś": {"base": "s", "mark": "acute", "upper": false},
	"ź": {"base": "z", "mark": "acute", "upper": false},

	# Grave
	"À": {"base": "A", "mark": "grave", "upper": true},
	"È": {"base": "E", "mark": "grave", "upper": true},
	"Ì": {"base": "I", "mark": "grave", "upper": true},
	"Ò": {"base": "O", "mark": "grave", "upper": true},
	"Ù": {"base": "U", "mark": "grave", "upper": true},
	"à": {"base": "a", "mark": "grave", "upper": false},
	"è": {"base": "e", "mark": "grave", "upper": false},
	"ì": {"base": "ı", "mark": "grave", "upper": false},
	"ò": {"base": "o", "mark": "grave", "upper": false},
	"ù": {"base": "u", "mark": "grave", "upper": false},

	# Circunflexo
	"Â": {"base": "A", "mark": "circumflex", "upper": true},
	"Ê": {"base": "E", "mark": "circumflex", "upper": true},
	"Î": {"base": "I", "mark": "circumflex", "upper": true},
	"Ô": {"base": "O", "mark": "circumflex", "upper": true},
	"Û": {"base": "U", "mark": "circumflex", "upper": true},
	"â": {"base": "a", "mark": "circumflex", "upper": false},
	"ê": {"base": "e", "mark": "circumflex", "upper": false},
	"î": {"base": "ı", "mark": "circumflex", "upper": false},
	"ô": {"base": "o", "mark": "circumflex", "upper": false},
	"û": {"base": "u", "mark": "circumflex", "upper": false},

	# Til
	"Ã": {"base": "A", "mark": "tilde", "upper": true},
	"Ñ": {"base": "N", "mark": "tilde", "upper": true},
	"Õ": {"base": "O", "mark": "tilde", "upper": true},
	"ã": {"base": "a", "mark": "tilde", "upper": false},
	"ñ": {"base": "n", "mark": "tilde", "upper": false},
	"õ": {"base": "o", "mark": "tilde", "upper": false},

	# Trema / Diaerese (inclui cirilico Ё/ё e Ї/ї)
	"Ä": {"base": "A", "mark": "diaeresis", "upper": true},
	"Ë": {"base": "E", "mark": "diaeresis", "upper": true},
	"Ï": {"base": "I", "mark": "diaeresis", "upper": true},
	"Ö": {"base": "O", "mark": "diaeresis", "upper": true},
	"Ü": {"base": "U", "mark": "diaeresis", "upper": true},
	"Ÿ": {"base": "Y", "mark": "diaeresis", "upper": true},
	"ä": {"base": "a", "mark": "diaeresis", "upper": false},
	"ë": {"base": "e", "mark": "diaeresis", "upper": false},
	"ï": {"base": "ı", "mark": "diaeresis", "upper": false},
	"ö": {"base": "o", "mark": "diaeresis", "upper": false},
	"ü": {"base": "u", "mark": "diaeresis", "upper": false},
	"ÿ": {"base": "y", "mark": "diaeresis", "upper": false},
	"Ё": {"base": "Е", "mark": "diaeresis", "upper": true},
	"ё": {"base": "е", "mark": "diaeresis", "upper": false},
	"Ї": {"base": "І", "mark": "diaeresis", "upper": true},
	"ї": {"base": "ı", "mark": "diaeresis", "upper": false},

	# Anel (Å/å)
	"Å": {"base": "A", "mark": "ring", "upper": true},
	"å": {"base": "a", "mark": "ring", "upper": false},

	# Cedilha (fr/pt/es/tr)
	"Ç": {"base": "C", "mark": "cedilla", "upper": true},
	"ç": {"base": "c", "mark": "cedilla", "upper": false},
	"Ş": {"base": "S", "mark": "cedilla", "upper": true},
	"ş": {"base": "s", "mark": "cedilla", "upper": false},

	# Ogonek (pl)
	"Ą": {"base": "A", "mark": "ogonek", "upper": true},
	"ą": {"base": "a", "mark": "ogonek", "upper": false},
	"Ę": {"base": "E", "mark": "ogonek", "upper": true},
	"ę": {"base": "e", "mark": "ogonek", "upper": false},

	# Ponto acima (pl/tr)
	"Ż": {"base": "Z", "mark": "dot_above", "upper": true},
	"ż": {"base": "z", "mark": "dot_above", "upper": false},
	"İ": {"base": "I", "mark": "dot_above", "upper": true},

	# Breve (tr/ru/uk)
	"Ğ": {"base": "G", "mark": "breve", "upper": true},
	"ğ": {"base": "g", "mark": "breve", "upper": false},
	"Й": {"base": "И", "mark": "breve", "upper": true},
	"й": {"base": "и", "mark": "breve", "upper": false},

	# Traco (pl)
	"Ł": {"base": "L", "mark": "stroke", "upper": true},
	"ł": {"base": "l", "mark": "stroke", "upper": false},
}

const CHAR_ALIAS_MAP: Dictionary = {
	"\u201c": "\"",
	"\u201d": "\"",
	"\u2018": "'",
	"\u2019": "'",
	"\u201a": "'",
	"\u2039": "'",
	"\u203a": "'",
	"\u02bc": "'",
	"\u2212": "-",
	"\u00a0": " ",
	"\u202f": " ",
	"\t": " ",
}

const LOWER_TO_UPPER_MAP: Dictionary = {
	"á": "Á", "à": "À", "â": "Â", "ã": "Ã", "ä": "Ä", "å": "Å",
	"é": "É", "è": "È", "ê": "Ê", "ë": "Ë",
	"í": "Í", "ì": "Ì", "î": "Î", "ï": "Ï",
	"ó": "Ó", "ò": "Ò", "ô": "Ô", "õ": "Õ", "ö": "Ö",
	"ú": "Ú", "ù": "Ù", "û": "Û", "ü": "Ü",
	"ý": "Ý", "ÿ": "Ÿ", "ç": "Ç", "ñ": "Ñ",
	"ß": "SS", "œ": "Œ", "æ": "Æ", "ø": "Ø",
	"ł": "Ł", "ą": "Ą", "ć": "Ć", "ę": "Ę", "ń": "Ń", "ś": "Ś", "ź": "Ź", "ż": "Ż",
	"ğ": "Ğ", "ş": "Ş", "ı": "I",
	"а": "А", "б": "Б", "в": "В", "г": "Г", "ґ": "Ґ", "д": "Д", "е": "Е", "є": "Є",
	"ё": "Ё", "ж": "Ж", "з": "З", "и": "И", "й": "Й", "і": "І", "ї": "Ї", "к": "К",
	"л": "Л", "м": "М", "н": "Н", "о": "О", "п": "П", "р": "Р", "с": "С", "т": "Т",
	"у": "У", "ф": "Ф", "х": "Х", "ц": "Ц", "ч": "Ч", "ш": "Ш", "щ": "Щ", "ъ": "Ъ",
	"ы": "Ы", "ь": "Ь", "э": "Э", "ю": "Ю", "я": "Я",
}


static func has_glyph(ch: String) -> bool:
	if ch.is_empty():
		return false
	if ch == " ":
		return true
	var key: String = ch.substr(0, 1)
	if BASE_GLYPHS.has(key) or DIACRITIC_MAP.has(key) or CHAR_ALIAS_MAP.has(key):
		return true
	return false


static func is_letter(ch: String) -> bool:
	if ch.is_empty():
		return false
	var c: String = ch.substr(0, 1)
	var code: int = c.unicode_at(0)
	if (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
		return true
	if DIACRITIC_MAP.has(c) or LOWER_TO_UPPER_MAP.has(c):
		return true
	if (code >= 0x0400 and code <= 0x04FF):
		return has_glyph(c)
	if c == "ß" or c == "ẞ" or c == "Ø" or c == "ø" or c == "Œ" or c == "œ" or c == "Æ" or c == "æ" or c == "İ" or c == "ı":
		return true
	return false


static func to_display_upper(text: String) -> String:
	if text.is_empty():
		return ""
	var out: String = ""
	for i: int in range(text.length()):
		var ch: String = text.substr(i, 1)
		if LOWER_TO_UPPER_MAP.has(ch):
			out += str(LOWER_TO_UPPER_MAP[ch])
		else:
			out += ch.to_upper()
	return out


static func _resolve_char(ch: String) -> String:
	if ch.is_empty():
		return " "
	var c: String = ch.substr(0, 1)
	if CHAR_ALIAS_MAP.has(c):
		return str(CHAR_ALIAS_MAP[c])
	return c


static func get_glyph_bitmap(ch: String) -> Dictionary:
	var c: String = _resolve_char(ch)
	if DIACRITIC_MAP.has(c):
		var spec: Dictionary = DIACRITIC_MAP[c] as Dictionary
		var base_ch: String = str(spec["base"])
		var mark: String = str(spec["mark"])
		var is_upper: bool = bool(spec["upper"])
		var base_entry: Dictionary = BASE_GLYPHS.get(base_ch, BASE_GLYPHS["."]) as Dictionary
		return _compose_diacritic(base_entry, mark, is_upper)
	if BASE_GLYPHS.has(c):
		var entry: Dictionary = BASE_GLYPHS[c] as Dictionary
		var src_rows: Array = entry["rows"] as Array
		var rows_copy: Array = []
		for r: int in range(GLYPH_HEIGHT):
			rows_copy.append(int(src_rows[r]))
		return {"w": int(entry["w"]), "rows": rows_copy, "top_rows": [0, 0]}
	var fallback_entry: Dictionary = BASE_GLYPHS["."] as Dictionary
	var fb_rows: Array = fallback_entry["rows"] as Array
	var fb_copy: Array = []
	for r: int in range(GLYPH_HEIGHT):
		fb_copy.append(int(fb_rows[r]))
	return {"w": int(fallback_entry["w"]), "rows": fb_copy, "top_rows": [0, 0]}


static func _compose_diacritic(base_entry: Dictionary, mark: String, is_upper: bool) -> Dictionary:
	var orig_w: int = int(base_entry["w"])
	var src_rows: Array = base_entry["rows"] as Array
	var w: int = orig_w
	var rows: Array = []
	var top_rows: Array = [0, 0]

	var needs_min_w: int = 3 if (
		mark == "acute"
		or mark == "grave"
		or mark == "circumflex"
		or mark == "tilde"
		or mark == "diaeresis"
		or mark == "ring"
		or mark == "breve"
		or mark == "stroke"
	) else 1
	if orig_w < needs_min_w:
		w = needs_min_w
	var pad_left: int = (w - orig_w) >> 1
	var shift_left: int = w - orig_w - pad_left

	for r: int in range(GLYPH_HEIGHT):
		rows.append(int(src_rows[r]) << shift_left)

	var cx: int = w >> 1
	if mark == "acute":
		if is_upper:
			top_rows[0] = top_rows[0] | (1 << clampi(w - 1 - mini(cx + 1, w - 1), 0, w - 1))
			top_rows[1] = top_rows[1] | (1 << clampi(w - 1 - cx, 0, w - 1))
		else:
			rows[0] = int(rows[0]) | (1 << clampi(w - 1 - mini(cx + 1, w - 1), 0, w - 1))
			rows[1] = int(rows[1]) | (1 << clampi(w - 1 - cx, 0, w - 1))
	elif mark == "grave":
		if is_upper:
			top_rows[0] = top_rows[0] | (1 << clampi(w - 1 - maxi(cx - 1, 0), 0, w - 1))
			top_rows[1] = top_rows[1] | (1 << clampi(w - 1 - cx, 0, w - 1))
		else:
			rows[0] = int(rows[0]) | (1 << clampi(w - 1 - maxi(cx - 1, 0), 0, w - 1))
			rows[1] = int(rows[1]) | (1 << clampi(w - 1 - cx, 0, w - 1))
	elif mark == "circumflex":
		var b_l: int = 1 << clampi(w - 1 - maxi(cx - 1, 0), 0, w - 1)
		var b_m: int = 1 << clampi(w - 1 - cx, 0, w - 1)
		var b_r: int = 1 << clampi(w - 1 - mini(cx + 1, w - 1), 0, w - 1)
		if is_upper:
			top_rows[0] = top_rows[0] | b_m
			top_rows[1] = top_rows[1] | b_l | b_r
		else:
			rows[0] = int(rows[0]) | b_m
			rows[1] = int(rows[1]) | b_l | b_r
	elif mark == "tilde":
		var lx: int = maxi(cx - 1, 0)
		var rx: int = mini(cx + 1, w - 1)
		var rr: int = mini(cx + 2, w - 1)
		var t_hi: int = (1 << (w - 1 - lx)) | (1 << (w - 1 - cx))
		var t_lo: int = (1 << (w - 1 - rx))
		if w >= 5:
			t_hi = (1 << (w - 1 - lx)) | (1 << (w - 1 - cx))
			t_lo = (1 << (w - 1 - rx)) | (1 << (w - 1 - rr))
		if is_upper:
			top_rows[0] = top_rows[0] | t_hi
			top_rows[1] = top_rows[1] | t_lo
		else:
			rows[0] = int(rows[0]) | t_hi
			rows[1] = int(rows[1]) | t_lo
	elif mark == "diaeresis":
		var dl: int = maxi(cx - 1, 0)
		var dr: int = mini(cx + 1, w - 1)
		var d_mask: int = (1 << (w - 1 - dl)) | (1 << (w - 1 - dr))
		if is_upper:
			top_rows[1] = top_rows[1] | d_mask
		else:
			rows[1] = int(rows[1]) | d_mask
	elif mark == "ring":
		var m_dot: int = 1 << clampi(w - 1 - cx, 0, w - 1)
		var m_sides: int = (1 << clampi(w - 1 - maxi(cx - 1, 0), 0, w - 1)) | (1 << clampi(w - 1 - mini(cx + 1, w - 1), 0, w - 1))
		if is_upper:
			top_rows[0] = top_rows[0] | m_sides
			top_rows[1] = top_rows[1] | m_dot
		else:
			rows[0] = int(rows[0]) | m_dot
			rows[1] = int(rows[1]) | m_sides
	elif mark == "breve":
		var br_sides: int = (1 << clampi(w - 1 - maxi(cx - 1, 0), 0, w - 1)) | (1 << clampi(w - 1 - mini(cx + 1, w - 1), 0, w - 1))
		var br_mid: int = 1 << clampi(w - 1 - cx, 0, w - 1)
		if is_upper:
			top_rows[0] = top_rows[0] | br_sides
			top_rows[1] = top_rows[1] | br_mid
		else:
			rows[0] = int(rows[0]) | br_sides
			rows[1] = int(rows[1]) | br_mid
	elif mark == "dot_above":
		var p_dot: int = 1 << clampi(w - 1 - cx, 0, w - 1)
		if is_upper:
			top_rows[1] = top_rows[1] | p_dot
		else:
			rows[1] = int(rows[1]) | p_dot
	elif mark == "cedilla":
		var cc: int = 1 << clampi(w - 1 - cx, 0, w - 1)
		var cl: int = 1 << clampi(w - 1 - maxi(cx - 1, 0), 0, w - 1)
		rows[8] = int(rows[8]) | cc
		rows[9] = int(rows[9]) | cl | cc
	elif mark == "ogonek":
		var ox: int = mini(w - 1, cx + 1)
		rows[8] = int(rows[8]) | (1 << (w - 1 - ox))
		rows[9] = int(rows[9]) | (1 << (w - 1 - maxi(ox - 1, 0))) | (1 << (w - 1 - ox))
	elif mark == "stroke":
		if is_upper:
			# Traco diagonal sobre a haste esquerda de L
			rows[3] = int(rows[3]) | (1 << (w - 1 - 1))
			rows[4] = int(rows[4]) | (1 << (w - 1 - 0)) | (1 << (w - 1 - 1))
			rows[5] = int(rows[5]) | (1 << (w - 1 - 0))
		else:
			# Traco diagonal sobre l
			rows[3] = int(rows[3]) | (1 << (w - 1 - 0))
			rows[4] = int(rows[4]) | (1 << (w - 1 - 1))
			rows[5] = int(rows[5]) | (1 << (w - 1 - 2))

	return {"w": w, "rows": rows, "top_rows": top_rows}


static func get_glyph_width(ch: String, scale: int = 1) -> int:
	var s: int = maxi(scale, 1)
	var c: String = _resolve_char(ch)
	if c == " ":
		return SPACE_WIDTH_PX * s
	if DIACRITIC_MAP.has(c):
		var spec: Dictionary = DIACRITIC_MAP[c] as Dictionary
		var base_entry: Dictionary = BASE_GLYPHS.get(str(spec["base"]), BASE_GLYPHS["."]) as Dictionary
		var mark: String = str(spec["mark"])
		var orig_w: int = int(base_entry["w"])
		var needs_min_w: int = 3 if (
			mark == "acute"
			or mark == "grave"
			or mark == "circumflex"
			or mark == "tilde"
			or mark == "diaeresis"
			or mark == "ring"
			or mark == "breve"
			or mark == "stroke"
		) else 1
		return maxi(orig_w, needs_min_w) * s
	if BASE_GLYPHS.has(c):
		return int((BASE_GLYPHS[c] as Dictionary)["w"]) * s
	return int((BASE_GLYPHS["."] as Dictionary)["w"]) * s


static func get_glyph_advance(ch: String, scale: int = 1) -> int:
	return get_glyph_width(ch, scale) + TRACKING_PX * maxi(scale, 1)


static func measure_text_width(text: String, scale: int = 1) -> int:
	if text.is_empty():
		return 0
	var s: int = maxi(scale, 1)
	var total: int = 0
	var length: int = text.length()
	for i: int in range(length):
		total += get_glyph_width(text.substr(i, 1), s)
		if i < length - 1:
			total += TRACKING_PX * s
	return total


static func truncate_text(text: String, max_width_px: int, scale: int = 1) -> String:
	if text.is_empty() or max_width_px <= 0:
		return ""
	var s: int = maxi(scale, 1)
	if measure_text_width(text, s) <= max_width_px:
		return text
	var ellipsis: String = "…"
	var ell_w: int = measure_text_width(ellipsis, s)
	if ell_w >= max_width_px:
		return ""
	var track: int = TRACKING_PX * s
	var budget: int = max_width_px - ell_w - track
	var out: String = ""
	var cur_w: int = 0
	for i: int in range(text.length()):
		var ch: String = text.substr(i, 1)
		var gw: int = get_glyph_width(ch, s)
		var add_w: int = gw if out.is_empty() else (track + gw)
		if cur_w + add_w > budget:
			break
		out += ch
		cur_w += add_w
	return out.strip_edges(false, true) + ellipsis


static func wrap_text_lines(text: String, max_width_px: int, scale: int = 1) -> PackedStringArray:
	return wrap_text_lines_varied(text, [], max_width_px, scale)


static func wrap_text_lines_varied(
	text: String,
	line_widths_px: Array[int],
	default_max_width_px: int,
	scale: int = 1
) -> PackedStringArray:
	var s: int = maxi(scale, 1)
	var fallback_w: int = maxi(default_max_width_px, 8)
	var lines: PackedStringArray = PackedStringArray()
	var words: PackedStringArray = text.split(" ", false)
	if words.is_empty():
		return lines

	var space_w: int = get_glyph_width(" ", s)
	var track: int = TRACKING_PX * s
	var space_adv: int = track + space_w + track

	var current: String = ""
	var current_w: int = 0
	var line_idx: int = 0
	var cur_max_w: int = maxi(line_widths_px[0], 8) if line_widths_px.size() > 0 else fallback_w

	for raw_word: String in words:
		var word: String = raw_word
		var word_w: int = measure_text_width(word, s)

		while word_w > cur_max_w:
			if not current.is_empty():
				lines.append(current)
				current = ""
				current_w = 0
				line_idx += 1
				cur_max_w = maxi(line_widths_px[line_idx], 8) if line_idx < line_widths_px.size() else fallback_w
				if word_w <= cur_max_w:
					break
			# Quebra palavra longa por pixel
			var chunk: String = ""
			var chunk_w: int = 0
			var split_pos: int = 0
			for ci: int in range(word.length()):
				var ch: String = word.substr(ci, 1)
				var gw: int = get_glyph_width(ch, s)
				var add_w: int = gw if chunk.is_empty() else (track + gw)
				if not chunk.is_empty() and chunk_w + add_w > cur_max_w:
					break
				chunk += ch
				chunk_w += add_w
				split_pos = ci + 1
			if split_pos <= 0:
				chunk = word.substr(0, 1)
				split_pos = 1
			lines.append(chunk)
			word = word.substr(split_pos)
			line_idx += 1
			cur_max_w = maxi(line_widths_px[line_idx], 8) if line_idx < line_widths_px.size() else fallback_w
			if word.is_empty():
				word_w = 0
				break
			word_w = measure_text_width(word, s)

		if word.is_empty():
			continue

		if current.is_empty():
			current = word
			current_w = word_w
		elif current_w + space_adv + word_w <= cur_max_w:
			current += " " + word
			current_w += space_adv + word_w
		else:
			lines.append(current)
			current = word
			current_w = word_w
			line_idx += 1
			cur_max_w = maxi(line_widths_px[line_idx], 8) if line_idx < line_widths_px.size() else fallback_w

	if not current.is_empty():
		lines.append(current)
	return lines


static func draw_text_on_bytes(
	bytes: PackedByteArray,
	img_w: int,
	img_h: int,
	channels: int,
	text: String,
	x: int,
	y: int,
	col: Color,
	scale: int = 1,
	alpha: float = 0.92,
	max_x_exclusive: int = -1,
	bold: bool = false,
	ink_jitter: float = 0.08
) -> int:
	if text.is_empty() or img_w <= 0 or img_h <= 0:
		return x
	var safe_ch: int = 4 if channels == 4 else 3
	var safe_scale: int = maxi(scale, 1)
	var x_limit: int = img_w if max_x_exclusive <= 0 else mini(max_x_exclusive, img_w)
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	var bold_alpha: float = alpha * 0.40
	var track_px: int = TRACKING_PX * safe_scale
	var base_jitter: float = clampf(ink_jitter, 0.0, 0.25)
	var min_factor: float = 1.0 - base_jitter
	var jitter_span: float = base_jitter / 31.0
	var cursor_x: int = x

	for i: int in range(text.length()):
		if cursor_x >= x_limit:
			break
		var ch: String = text.substr(i, 1)
		if ch == " " or ch == "\u00a0" or ch == "\u202f" or ch == "\t":
			cursor_x += SPACE_WIDTH_PX * safe_scale + track_px
			continue
		var bmp: Dictionary = get_glyph_bitmap(ch)
		var gw: int = int(bmp["w"])
		var rows: Array = bmp["rows"] as Array
		var top_rows: Array = bmp["top_rows"] as Array

		# Desenha top_rows (diacriticos maiusculos: dy = -2, -1)
		for ti: int in range(2):
			var t_bits: int = int(top_rows[ti])
			if t_bits == 0:
				continue
			var base_py: int = y + (ti - 2) * safe_scale
			_blit_glyph_row(
				bytes, img_w, img_h, safe_ch, t_bits, gw, cursor_x, base_py,
				safe_scale, x_limit, ir, ig, ib, alpha, bold, bold_alpha, min_factor, jitter_span
			)

		# Desenha corpo principal (dy = 0..9)
		for gy: int in range(GLYPH_HEIGHT):
			var row_bits: int = int(rows[gy])
			if row_bits == 0:
				continue
			var base_py: int = y + gy * safe_scale
			_blit_glyph_row(
				bytes, img_w, img_h, safe_ch, row_bits, gw, cursor_x, base_py,
				safe_scale, x_limit, ir, ig, ib, alpha, bold, bold_alpha, min_factor, jitter_span
			)

		cursor_x += gw * safe_scale + track_px
	return cursor_x


static func _blit_glyph_row(
	bytes: PackedByteArray,
	img_w: int,
	img_h: int,
	channels: int,
	row_bits: int,
	gw: int,
	cursor_x: int,
	base_py: int,
	safe_scale: int,
	x_limit: int,
	ir: float,
	ig: float,
	ib: float,
	alpha: float,
	bold: bool,
	bold_alpha: float,
	min_factor: float,
	jitter_span: float
) -> void:
	for gx: int in range(gw):
		if (row_bits & (1 << (gw - 1 - gx))) == 0:
			continue
		var base_px: int = cursor_x + gx * safe_scale
		for sy: int in range(safe_scale):
			var py: int = base_py + sy
			if py < 0 or py >= img_h:
				continue
			var row_off: int = py * img_w
			for sx: int in range(safe_scale):
				var px: int = base_px + sx
				if px < 0 or px >= x_limit:
					continue
				_blend_pixel(bytes, row_off + px, px, py, channels, ir, ig, ib, alpha, min_factor, jitter_span)
				if bold and (px + 1) < x_limit:
					_blend_pixel(bytes, row_off + px + 1, px + 1, py, channels, ir, ig, ib, bold_alpha, min_factor, jitter_span)


static func _blend_pixel(
	bytes: PackedByteArray,
	pix_idx: int,
	x: int,
	y: int,
	channels: int,
	ir: float,
	ig: float,
	ib: float,
	alpha: float,
	min_factor: float,
	jitter_span: float
) -> void:
	var h: int = ((x * 73856093) ^ (y * 19349663)) & 31
	var eff_a: float = clampf(alpha * (min_factor + float(h) * jitter_span), 0.0, 1.0)
	if eff_a <= 0.0:
		return
	var inv_a: float = 1.0 - eff_a
	var off: int = pix_idx * channels
	bytes[off] = clampi(int(round(float(bytes[off]) * inv_a + ir * eff_a)), 0, 255)
	bytes[off + 1] = clampi(int(round(float(bytes[off + 1]) * inv_a + ig * eff_a)), 0, 255)
	bytes[off + 2] = clampi(int(round(float(bytes[off + 2]) * inv_a + ib * eff_a)), 0, 255)
	if channels == 4:
		bytes[off + 3] = 255
