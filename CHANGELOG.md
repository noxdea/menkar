# Changelog

## 0.1.2 - 2026-12-28

- Detect Windows-1250, Windows-1251, Windows-1253 to Windows-1257, ISO-8859-2,
  KOI8-R, KOI8-U, IBM866, and Windows-874. Text in them was reported as
  Windows-1252 or binary. They are also accepted as hints.
- Detect ISO-8859-4, ISO-8859-5, ISO-8859-6, ISO-8859-13, ISO-8859-15,
  ISO-8859-16, IBM850, IBM852, IBM855, macRoman, and macCyrillic.
- Recognize Japanese, Chinese, and Korean text with characters of vendor
  extensions, such as ①, ㈱, and 髙 in EUC-JP, and report it as CP51932, eucJP-ms,
  CP50221, GB18030, or CP949. It was taken for another language or for binary.
- Do not read European text with few accented letters as Chinese.
- Detect UTF-32 without a BOM when the text is not Latin. It was reported as
  binary.

## 0.1.1 - 2026-12-24

- Detect short legacy text, UTF-16, and binary data without scanning large
  character tables or every byte in Ruby. Four bytes of GBK took over 20 ms.
- Rank legacy encodings by how often their everyday characters occur. Short
  Japanese, Chinese, and Korean text with little kana or many ASCII letters was
  often taken for another language. Confidence values changed with the scores,
  and a hint counts for more when there are only a few characters to judge.
- Detect UTF-16 without a BOM when the text holds little ASCII. It was reported
  as binary.
- Ignore UTF-16 and UTF-32 hints for ASCII bytes, which those encodings cannot
  decode. Empty input still takes the encoding of any hint.
- Do not report mixed newlines when the sample ends inside a CRLF.
- Add `Menkar.candidates`, which ranks every encoding that fits the bytes.
- Add `Menkar.unencodable`, which lists the characters an encoding cannot hold.
- Accept `hint:` in `Menkar.detect_file`.

## 0.1.0 - 2026-09-16

- Initial release
