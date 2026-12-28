# frozen_string_literal: true

require "tempfile"
require_relative "test_helper"

class DetectionTest < Minitest::Test
  BOMS = {
    Encoding::UTF_8 => "\xEF\xBB\xBF".b,
    Encoding::UTF_16LE => "\xFF\xFE".b,
    Encoding::UTF_16BE => "\xFE\xFF".b,
    Encoding::UTF_32LE => "\xFF\xFE\x00\x00".b,
    Encoding::UTF_32BE => "\x00\x00\xFE\xFF".b
  }.freeze

  def test_bom_wins_and_longest_bom_is_matched_first
    BOMS.each do |encoding, bom|
      bytes = bom + "alpha\r\nbeta\r\n".encode(encoding).b
      result = Menkar.detect(bytes, hint: "EUC-JP")
      assert_equal encoding, result.encoding
      assert_equal bom, result.bom
      assert_equal 1.0, result.confidence
      assert_equal :crlf, result.newline
      refute result.binary
    end
  end

  def test_nul_distribution_distinguishes_bomless_utf16_and_utf32
    [Encoding::UTF_16LE, Encoding::UTF_16BE, Encoding::UTF_32LE, Encoding::UTF_32BE].each do |encoding|
      result = Menkar.detect("plain text\nsecond line\n".encode(encoding).b)
      assert_equal encoding, result.encoding
      refute result.binary
    end
  end

  def test_binary_detection_does_not_reject_unicode_boms
    assert Menkar.binary?("\x00\x01\x02\x03".b * 20)
    assert Menkar.detect("\x00\x01\x02\x03".b * 20).binary
    refute Menkar.binary?("\xFF\xFEa\x00".b)
  end

  def test_arbitrary_bytes_are_safely_classified
    random = Random.new(12_345)
    256.times do
      bytes = random.bytes(random.rand(0..512))
      result = Menkar.detect(bytes)
      assert_includes [true, false], result.binary
      assert_operator result.confidence, :>=, 0.0
      assert_operator result.confidence, :<=, 1.0
    end
  end

  def test_utf8_ascii_hint_newlines_and_indentation
    text = "root\n    one\n        two\n"
    result = Menkar.detect(text)
    assert_equal Encoding::UTF_8, result.encoding
    assert_equal 0.5, result.confidence
    assert_equal :lf, result.newline
    assert_equal [:space, 4], [result.indent.style, result.indent.width]

    hinted = Menkar.detect(text, hint: {encoding: "Shift_JIS"})
    assert_equal Encoding::Windows_31J, hinted.encoding
  end

  def test_mixed_newlines_tabs_and_short_text
    result = Menkar.detect("x\r\n\tone\ry\n")
    assert_equal :mixed, result.newline
    assert_equal [:tab, nil], [result.indent.style, result.indent.width]
    refute Menkar.detect("one line\n").binary
  end

  def test_detect_file_is_bounded
    Tempfile.create("menkar") do |file|
      file.binmode
      file.write("a" * 100_000)
      file.flush
      assert_equal Encoding::UTF_8, Menkar.detect_file(file.path, sample: 4096).encoding
    end
  end

  def test_invalid_inputs_are_rejected
    assert_raises(Menkar::Error) { Menkar.detect(nil) }
    assert_raises(Menkar::Error) { Menkar.detect("x", sample: 3) }
    assert_raises(Menkar::Error) { Menkar.detect("x", sample: Menkar::MAX_SAMPLE + 1) }
    assert_raises(Menkar::Error) { Menkar.detect("x", hint: "not-an-encoding") }
    assert_raises(Menkar::Error) { Menkar.detect("x", hint: "US-ASCII") }
    assert_raises(Menkar::Error) { Menkar.detect_file("bad\0path") }
  end

  def test_value_objects_are_immutable_on_all_supported_rubies
    detection = Menkar.detect("text")
    assert_predicate detection, :frozen?
    refute_respond_to detection, :encoding=
    assert_same detection, detection.with
  end

  def test_short_text_is_not_mistaken_for_another_language
    {
      "失敗した処理を再実行する" => %w[Windows-31J EUC-JP],
      "status: 実行待ち\n" => %w[Windows-31J EUC-JP],
      "month: 月曜日\n" => %w[Windows-31J EUC-JP],
      "  Language: 语言\n" => %w[GBK],
      "LastRetry: 最后一次重试\n" => %w[GBK],
      "  Class: 類別\n" => %w[Big5],
      "error: 處理失敗，請重試\n" => %w[Big5],
      "delete: 삭제하시겠습니까?\n" => %w[EUC-KR],
      "네트워크 암호 변경 옵션" => %w[EUC-KR],
      "- 충격\n" => %w[EUC-KR],
      "图标" => %w[GBK],
      "- Löwa\n- Álex\n- Järvi\n" => %w[Windows-1252],
      "redefinição da operação" => %w[Windows-1252],
      "Annuler\u00A0?" => %w[Windows-1252],
      "ﾌﾘｶﾞﾅ,ﾔﾏﾀﾞ ﾀﾛｳ" => %w[Windows-31J],
      "ｱ" => %w[Windows-31J]
    }.each do |text, encodings|
      encodings.each do |name|
        assert_equal Encoding.find(name), Menkar.detect(text.encode(name).b).encoding, "#{text} in #{name}"
      end
    end
  end

  def test_single_byte_encodings_are_told_apart_by_their_letters
    {
      "Příliš žluťoučký kůň úpěl ďábelské ódy" => %w[Windows-1250 ISO-8859-2],
      "Zażółć gęślą jaźń" => %w[Windows-1250 ISO-8859-2],
      "Привет, мир! Файл не найден, попробуйте ещё раз" => %w[Windows-1251 KOI8-R IBM866],
      "Привіт, світе! Файл не знайдено, спробуйте ще раз" => %w[Windows-1251 KOI8-U],
      "Ξεσκεπάζω την ψυχοφθόρα βδελυγμία" => %w[Windows-1253],
      "Pijamalı hasta yağız şoföre çabucak güvendi" => %w[Windows-1254],
      "דג סקרן שט בים מאוכזב ולפתע מצא חברה" => %w[Windows-1255],
      "النص العربي في هذا الملف القديم" => %w[Windows-1256],
      "Įlinkdama fechtuotojo špaga sublykčiojusi pragręžė apvalų arbūzą" => %w[Windows-1257],
      "เป็นมนุษย์สุดประเสริฐเลิศคุณค่า" => %w[Windows-874],
      "Le cœur déçu mais l'âme plutôt naïve" => %w[Windows-1252],
      "<B>Österreich</B> <A>España</A>" => %w[Windows-1252]
    }.each do |text, encodings|
      encodings.each do |name|
        bytes = text.encode(name).b
        detection = Menkar.detect(bytes)
        assert_equal Encoding.find(name), detection.encoding, "#{text} in #{name}"
        assert Menkar.roundtrip?(bytes, detection)
      end
    end
  end

  def test_bomless_utf32_outside_of_latin_is_not_binary
    [Encoding::UTF_32LE, Encoding::UTF_32BE].each do |encoding|
      assert_equal encoding, Menkar.detect("Привет, мир\n".encode(encoding).b).encoding
    end
  end

  def test_bomless_utf16_with_little_ascii_is_not_binary
    ["日本語のテキスト\nです。\n", "一　二\n", "Привет, мир\n", "한국어 문장\n"].each do |text|
      %w[UTF-16LE UTF-16BE].each do |name|
        bytes = text.encode(name).b
        result = Menkar.detect(bytes)
        assert_equal Encoding.find(name), result.encoding, "#{text} in #{name}"
        assert_equal text, Menkar.decode(bytes, result)
      end
    end
  end

  def test_empty_input_takes_the_encoding_of_any_hint
    %w[UTF-8 UTF-16LE UTF-16BE UTF-32LE UTF-32BE Windows-31J EUC-JP ISO-2022-JP GBK Big5 EUC-KR Windows-1252].each do |hint|
      result = Menkar.detect("".b, hint: hint)
      assert_equal Encoding.find(hint), result.encoding
      assert_equal "", Menkar.decode("".b, result)
      refute result.binary
    end
    assert_equal Encoding::UTF_8, Menkar.detect("".b).encoding
  end

  def test_hint_decides_the_encoding_of_a_few_characters
    {"GBK" => %w[桂 陕 秦], "Big5" => %w[陸 溫 衛], "EUC-KR" => %w[벌 늪]}.each do |name, texts|
      texts.each { |text| assert_equal Encoding.find(name), Menkar.detect(text.encode(name).b, hint: name).encoding, text }
    end
    sentence = "失敗した処理を再実行する".encode(Encoding::EUC_JP).b
    assert_equal Encoding::EUC_JP, Menkar.detect(sentence, hint: "GBK").encoding
  end

  def test_ascii_ignores_hints_that_cannot_decode_it
    %w[UTF-16LE UTF-16BE UTF-32LE UTF-32BE].each do |hint|
      result = Menkar.detect("plain\n", hint: hint)
      assert_equal Encoding::UTF_8, result.encoding
      assert_equal "plain\n", Menkar.decode("plain\n", result)
    end
  end

  def test_samples_ending_inside_a_character_or_newline
    text = "日本語\r\n本文です\r\n" * 4
    %w[UTF-8 Windows-31J EUC-JP ISO-2022-JP UTF-16LE UTF-16BE].each do |name|
      bytes = text.encode(name).b
      (24...bytes.bytesize).each do |sample|
        result = Menkar.detect(bytes, sample: sample)
        assert_equal [Encoding.find(name), :crlf], [result.encoding, result.newline], "#{name} at #{sample}"
      end
    end
  end

  def test_detect_file_accepts_a_hint
    Tempfile.create("menkar") do |file|
      file.write("plain")
      file.flush
      assert_equal Encoding::EUC_JP, Menkar.detect_file(file.path, hint: "EUC-JP").encoding
      assert_raises(Menkar::Error) { Menkar.detect_file(file.path, hint: "nope") }
    end
  end

  def test_vendor_characters_keep_the_language
    {
      "第①章 ㈱山田商事の請求書について" => "CP51932",
      "髙橋さんと﨑山さんが来ました｡" => "CP51932",
      "丂丄の補助漢字と①を使う文書です。" => "eucJP-ms",
      "半角ｶﾅと①の混在" => "CP50221",
      "똠방각하 펲시콜라를 마셨다" => "CP949",
      "这是一个测试文件，请查看𠮷字。" => "GB18030"
    }.each do |text, name|
      bytes = text.encode(name).b
      detection = Menkar.detect(bytes)
      assert_equal Encoding.find(name), detection.encoding, text
      assert_equal text, Menkar.decode(bytes, detection)
      assert Menkar.roundtrip?(bytes, detection)
    end
    assert_equal Encoding::EUC_KR, Menkar.detect("안녕하세요 여러분".encode("EUC-KR").b).encoding
    assert_equal Encoding::CP949, Menkar.detect("안녕하세요 여러분".encode("EUC-KR").b, hint: "CP949").encoding
  end

  def test_encodings_of_dos_mac_and_iso
    russian = "Все люди рождаются свободными и равными в своем достоинстве и правах."
    {
      "ISO-8859-5" => russian, "IBM855" => russian, "macCyrillic" => russian,
      "ISO-8859-6" => "يولد جميع الناس أحرارا متساوين في الكرامة والحقوق",
      "ISO-8859-15" => "L'œuf et le cœur coûtent 10 € à la sœur",
      "IBM850" => "Tous les êtres humains naissent libres et égaux en dignité, là où ça commence",
      "macRoman" => "Tous les êtres humains naissent libres et égaux en dignité, là où ça commence",
      "IBM852" => "Wszyscy ludzie rodzą się wolni i równi pod względem swej godności i swych praw",
      "ISO-8859-4" => "Visi cilvēki piedzimst brīvi un vienlīdzīgi savā pašcieņā un tiesībās"
    }.each do |name, text|
      bytes = text.encode(name).b
      assert_equal text, Menkar.decode(bytes, Menkar.detect(bytes)), name
      assert_equal Encoding.find(name), Menkar.detect(bytes, hint: name).encoding
    end
    assert_equal Encoding::Windows_1251, Menkar.detect(russian.encode("Windows-1251").b).encoding
  end

  def test_candidates_rank_every_encoding_that_fits
    bytes = "失敗".encode("EUC-JP").b
    candidates = Menkar.candidates(bytes)
    assert_equal Menkar.detect(bytes), candidates.first
    assert_equal candidates.map(&:confidence).sort.reverse, candidates.map(&:confidence)
    assert_equal candidates.map(&:encoding).uniq, candidates.map(&:encoding)
    assert_includes candidates.map(&:encoding), Encoding::GBK
    candidates.each { |candidate| assert Menkar.roundtrip?(bytes, candidate) }
    assert_equal Encoding::GBK, Menkar.candidates(bytes, hint: "GBK").find { |candidate| candidate.encoding == Encoding::GBK }.encoding

    assert_equal Encoding::UTF_8, Menkar.candidates("日本").first.encoding
    assert_equal [Encoding::UTF_8], Menkar.candidates("\xEF\xBB\xBFa".b).map(&:encoding)
    assert_empty Menkar.candidates("\x00\x01\x02\x03".b * 20)
    assert_raises(Menkar::Error) { Menkar.candidates("x", sample: 3) }
  end

  def test_newline_kinds
    {"a" => :none, "a\n" => :lf, "a\r\n" => :crlf, "a\rb" => :cr, "a\rb\n" => :mixed, "a\r\nb\n" => :mixed}.each do |text, kind|
      assert_equal kind, Menkar.detect(text).newline, text.inspect
    end
  end

  def test_indentation
    {
      "a\nb\n" => nil, "  a\n    b\n      c\n" => [:space, 2], "   a\n      b\n" => [:space, 3], "        a\n                b\n" => [:space, 8],
      " a\n   b\n     c\n" => [:space, 1], "\ta\n\t\tb\n  c\n" => [:tab, nil], "\ta\n  b\n" => [:space, 2]
    }.each do |text, expected|
      indent = Menkar.detect(text).indent
      expected ? assert_equal(expected, [indent.style, indent.width], text.inspect) : assert_nil(indent)
    end
  end

  def test_control_characters_make_input_binary
    ["\x01\x02\x03\x04".b, "\xFF\x01\x01aaaaaaa".b, "#{"ab" * 50}\0".encode(Encoding::UTF_16LE).b].each do |bytes|
      result = Menkar.detect(bytes)
      assert_equal [true, nil, 1.0, nil], [result.binary, result.encoding, result.confidence, result.newline], bytes.inspect
      assert_same true, Menkar.binary?(bytes)
    end
  end

  def test_the_shortest_bomless_utf16_and_utf32
    ["a", "ab", "a\n", "\na", "日本ab"].each do |text|
      [Encoding::UTF_16LE, Encoding::UTF_16BE, Encoding::UTF_32LE, Encoding::UTF_32BE].each do |encoding|
        assert_equal encoding, Menkar.detect(text.encode(encoding).b).encoding, "#{text.inspect} in #{encoding}"
      end
    end
  end

  def test_detect_file_agrees_with_detect
    bytes = "日本語\r\n  本文です\r\n".encode(Encoding::Windows_31J).b * 2
    Tempfile.create("menkar") do |file|
      file.binmode
      file.write(bytes)
      file.flush
      (20..bytes.bytesize).each { |sample| assert_equal Menkar.detect(bytes, sample: sample), Menkar.detect_file(file.path, sample: sample), sample.to_s }
    end
    [nil, "a\xFF"].each { |path| assert_raises(Menkar::Error) { Menkar.detect_file(path) } }
    assert_equal Encoding::UTF_8, Menkar.detect("plain", sample: 4).encoding
  end

  def test_candidates_leave_out_encodings_that_do_not_fit
    assert_equal Encoding::UTF_8, Menkar.candidates("plain").first.encoding
    candidates = Menkar.candidates("Привет, мир! Файл не найден".encode("Windows-1251").b)
    assert_equal Encoding::Windows_1251, candidates.first.encoding
    refute_includes candidates.map(&:encoding), Encoding::KOI8_R
    assert_operator Menkar.candidates("失敗".encode("EUC-JP").b).map(&:confidence).uniq.length, :>, 2
  end
end
