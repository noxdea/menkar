# Changelog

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
