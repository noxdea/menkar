# frozen_string_literal: true

module Menkar
  module EncodingScorer
    CANDIDATES = [
      [Encoding::Windows_31J, :japanese],
      [Encoding::EUC_JP, :japanese],
      [Encoding::ISO_2022_JP, :japanese],
      [Encoding::GBK, :simplified_chinese],
      [Encoding::Big5, :traditional_chinese],
      [Encoding::EUC_KR, :korean],
      [Encoding::Windows_1252, :western]
    ].freeze

    # Vendor encodings with more characters, such as ① and 髙, for text that the standard one cannot hold.
    WIDER = {
      Encoding::EUC_JP => [Encoding::CP51932, Encoding::EUC_JP_MS],
      Encoding::ISO_2022_JP => [Encoding::CP50221],
      Encoding::GBK => [Encoding::GB18030],
      Encoding::EUC_KR => [Encoding::CP949]
    }.freeze

    # The language scores look at the text up to this many non-ASCII characters.
    EVIDENCE = /\A(?:[\x00-\x7F]*+[^\x00-\x7F]){1,4096}/

    # The most frequent characters of each language.
    COMMON = {
      japanese: "のにをはがとでてし日一国会人年大十二本中長出三同時政事自行社見月分議後前民生連五発間対上部東者党地合市業内相方四定今回新" \
        "場金員九入選立開手米力学問高代明実円関決子動京全目表戦経通外最言氏現理調体化田当八六約主題下首意法不来作性的要用制治度務" \
        "強気小七成期公野協取都和統以機平総加山思家話世受区領多県続進正安設保改数記院女初北午指権心界支第産結百派点教報済書府活原" \
        "先共得解名交資予川向際査勝面委告軍文反元重近千考判認画海参売利組知案道信策集在件団別物側任引使求所次水半品昨論計死官増係" \
        "感特情投示変打男基私各始島直両朝革価式確村提運終挙果西勢減台広容必応演電歳住争談能無再位置企真流格有疑口過局少放税検藤町" \
        "常校料沢裁状工建語球営空職証土与急止送援供可役構木割聞身費付施切由説転食比難防補車優夫研収断井何南石足違消境神番規術護展" \
        "態導鮮備宅害配副算視条幹独警宮究育席輸訪楽起万着乗店述残想線率病農州武声質念待試族象銀域助労例衛然早張映限親額監環験追審" \
        "商葉義伝働形景落欧担好退準賞訴辺造英被株頭技低毎医復仕去姿味負閣韓渡失移差衆個門写評課末守若脳極種美岡影命含福蔵量望松非" \
        "撃佐核観察整段横融型白深字答夜製票況音申様財港識注呼渉達更削除登録火完処像履歴概編",
      simplified_chinese: "的一是不了在人有我他这个们中来上大为和国地到以说时要就出会可也你对生能而子那得于着下自之年过发后作里用道行所然家种事成方" \
        "多经么去法学如都同现当没动面起看定天分还进好小部其些主样理心她本前开但因只从想实日军者意无力它与长把机十民第公此已工使情" \
        "明性知全三又关点正业外将两高间由问很最重并物手应战向头文体政美相见被利什二等产或新己制身果加西斯月话合回特代内信表化老给" \
        "世位次度门任常先海通教儿原东声提立及比员解水名真论处走义各入几口认条平系气题活尔更别打女变四神总何电数安少报才结反受目太" \
        "量再感建务做接必场件计管期市直德资命山金指克许统区保至队形社便空决治展马科司五基眼书非则听白却界达光放强即像难且权思王象" \
        "完设式色路记南品住告类求据程北边死张该交规万取拉格望觉术领共确传师观清今切院让识候带导争运笔失败置户密码请您返录存删除消" \
        "添修改型号错误州江城县镇村街刘李陈杨黄赵周吴徐孙胡朱林郭罗宋谢韩唐冯董萧曹袁邓傅沈曾彭吕苏卢蒋蔡贾丁魏薛叶阎余潘杜戴夏钟" \
        "汪田姜范石器图选邮未备片息收示移享网标音按照项连显证字款包访符单若输账登配需容帐查试序车锁频线装允功盘键卡吗支择续页付创" \
        "含复持操服载历启库获送须印找注络钥始屏幕播星检继视控描模版状签编联调近写箱纸购助态醒链限台",
      traditional_chinese: "的一是不了在人有我他這個們中來上大為和國地到以說時要就出會可也你對生能而子那得於著下自之年過發後作裡用道行所然家種事成方" \
        "多經麼去法學如都同現當沒動面起看定天分還進好小部其些主樣理心她本前開但因只從想實日軍者意無力它與長把機十民第公此已工使情" \
        "明性知全三又關點正業外將兩高間由問很最重並物手應戰向頭文體政美相見被利什二等產或新己制身果加西斯月話合回特代內信表化老給" \
        "世位次度門任常先海通教兒原東聲提立及比員解水名真論處走義各入幾口認條平系氣題活爾更別打女變四神總何電數安少報才結反受目太" \
        "量再感建務做接必場件計管期市直德資命山金指克許統區保至隊形社便空決治展馬科司五基眼書非則聽白卻界達光放強即像難且權思王象" \
        "完設式色路記南品住告類求據程北邊死張該交規萬取拉格望覺術領共確傳師觀清今切院讓識候帶導爭運筆失敗置戶密碼請您返錄存刪除消" \
        "添修改型號錯誤鐘秒州江城縣鎮鄉村街劉李陳楊黃趙周吳徐孫胡朱林郭羅宋謝韓唐馮董蕭曹袁鄧傅沈曾彭呂蘇盧蔣蔡賈丁魏薛葉閻余潘杜" \
        "戴夏汪田姜范石帳裝連啟輸字選片網檔項器登移包鎖收需線享訊郵音示料案證影絡圖按未卡聯送擇標款碟嗎步視驗停容稱試須每列模檢功" \
        "含續允限顯服庫找若付儲封轉配照繼讀額備執支磁頁風止覽鍵換星箱組製車鑰互幕查測載元單往徑控螢購供",
      korean: "이다는을에의가은한하로있것수나그되사지고기리대시어아자도서인정해라부장보전제일스주으과여구상안비면만를들할합니습세요오없" \
        "성모원신동용연화무관계문조거공선유트드및입저음적내생각월년분초록호삭름실번회개간약남녀물운마바카타파영말때더많우외새국중" \
        "미와경방산소당통재위었했던러르였같려양금명목치심발현진행식단체등학교반속력불권민족건강천백둘셋넷토크프레임데류검색추설메" \
        "뉴결업활표출열닫취완료패작증별태버퍼터베블루브랜노달감법률종론규칙질답변게판글쓴읽준점차청북란빨흰황두얼굴눈손머꽃집길밤" \
        "낮침늘후잘못욱또편예술악울끝험직접필된될며까처럼큼십않디함확암키항알앱잠택됩포님른복람겠됨밀든션쪽테야래최네림플허송페값" \
        "능링받액형근았응램본클린벤워축커코량티피환역올충져찾날락잔콘평볼웃배릭막책너매웨절참템갑격균살존즈텍품효견널왼움텐튼겨급" \
        "누랙륨석언"
    }.transform_values(&:freeze).freeze

    # Rows that hold the everyday characters of each character set. Text read in a wrong
    # encoding mostly lands on the rare characters outside of them.
    EVERYDAY = {
      Encoding::Windows_31J => [0x88..0x97, [*0x40..0x7E, *0x80..0xFC]],
      Encoding::EUC_JP => [0xB0..0xCF, 0xA1..0xFE],
      Encoding::GBK => [0xB0..0xD7, 0xA1..0xFE],
      Encoding::Big5 => [0xA4..0xC6, [*0x40..0x7E, *0xA1..0xFE]],
      Encoding::EUC_KR => [0xB0..0xC8, 0xA1..0xFE]
    }.to_h do |encoding, (leads, trails)|
      characters = leads.flat_map { |lead| trails.map { |trail| [lead, trail].pack("C2") } }
      utf8 = characters.join.force_encoding(encoding).encode(Encoding::UTF_8, invalid: :replace, undef: :replace, replace: "")
      [encoding, /[#{utf8}]+/]
    end.freeze
    private_constant :EVERYDAY

    # Written Chinese, Japanese, and Korean score above this, and other text read as such below.
    EAST_ASIAN_SCORE = 1.3
    private_constant :EAST_ASIAN_SCORE

    # String#count expands a character range into a table on every call, which takes
    # milliseconds for wide ranges however short the text is.
    KANA = /[\u3040-\u30FF]+/
    HALFWIDTH_KANA = /[\uFF61-\uFF9F]+/
    CJK_PUNCTUATION = /[\u3000-\u301F\uFF01-\uFF5E]+/
    LATIN = /[\u00C0-\u00FF]+/
    # A single character inside a word of ASCII letters is an accented letter and the one after it.
    LONELY = /(?<=[A-Za-z])[^\x00-\x7F](?![^\x00-\x7F])/
    WESTERN = /(?<![^\x00-\x7F])[\u00A0\u00A1\u00A3\u00A7-\u00AB\u00AE\u00B0\u00B4\u00B7\u00BA-\u00BF\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u0178\u2013-\u2026\u20AC](?![^\x00-\x7F])/

    module_function

    def encodings = CANDIDATES.map(&:first) | SingleByte::ENCODINGS.keys | WIDER.values.flatten

    # Every encoding that can hold the bytes, best first. Lazy, as decoding takes most of the time.
    def ranked(bytes, hint, truncated:)
      scored = CANDIDATES.filter_map do |standard, language|
        encoding, text = decode_wide(bytes, standard, hint, truncated: truncated)
        next unless text && textual?(text)

        score = language_score(text, standard, language)
        score -= 0.1 unless encoding == standard || encoding == hint
        [score + (encoding == hint ? hint_score(text) : 0), encoding, text]
      end
      best = scored.max_by(&:first)
      if best.nil? || best[1] == Encoding::Windows_1252 || best[0] < EAST_ASIAN_SCORE || SingleByte::ENCODINGS.key?(hint)
        scored += single_bytes(bytes, hint, best)
      end
      scored.sort_by.with_index { |(score, _encoding, _text), index| [-score, index] }.lazy.filter_map do |score, encoding, text|
        text ||= decode(bytes, encoding, truncated: truncated)
        [encoding, confidence(score), text] if text && textual?(text)
      end
    end

    # A few characters say little about the language, so a hint counts for more.
    def hint_score(text) = 0.7 + 0.5.fdiv(text.count(text.encoding == Encoding::BINARY ? "\x80-\xFF".b : "^\x00-\x7F").clamp(1..))
    private_class_method :hint_score

    # The other single-byte encodings, scored by how much better than the best one they fit.
    def single_bytes(bytes, hint, best)
      shares = SingleByte.shares(bytes)
      western = shares.delete(Encoding::Windows_1252)
      least = best && best[1] == Encoding::Windows_1252 && western ? western + 0.01 : 0.95 + 0.2.fdiv(bytes.count("\x80-\xFF".b).clamp(1..))
      shares.filter_map do |encoding, share|
        next if share < 0.5 && encoding != hint

        # It differs from Windows-1252 only in rare symbols, so any better fit is a sign.
        required = encoding == Encoding::ISO_8859_15 && western || least
        score = best ? best[0] + (share - required) * 0.5 : 0.2 + share * 2
        [score + (encoding == hint ? hint_score(bytes) : 0), encoding]
      end
    end
    private_class_method :single_bytes

    # The narrowest encoding of a family that holds the bytes, or the hinted one.
    def decode_wide(bytes, standard, hint, truncated:)
      encodings = [standard, *WIDER[standard]]
      # CP50221 takes bytes outside of ASCII for halfwidth kana, but such text is no JIS.
      encodings -= [Encoding::CP50221] unless bytes.ascii_only?
      encodings.partition { |encoding| encoding == hint }.flatten.each do |encoding|
        text = decode(bytes, encoding, truncated: truncated)
        return [encoding, text] if text
      end
      nil
    end

    def decode(bytes, encoding, truncated:)
      cuts = truncated ? 0..[4, bytes.bytesize].min : 0..0
      cuts.each do |cut|
        source = bytes.byteslice(0, bytes.bytesize - cut).dup.force_encoding(encoding)
        next unless source.valid_encoding?

        text = source.encode(Encoding::UTF_8)
        # The sample may end between the two characters of a CRLF.
        return truncated ? text.chomp("\r") : text
      rescue EncodingError
        next
      end
      nil
    end

    def textual?(text)
      return true if text.empty?
      return false if text.include?("\0")

      text.count("\x00-\x08\x0B\x0E-\x1F").fdiv(text.length) < 0.05
    end

    # Whether text read as UTF-16 looks written rather than like reinterpreted data.
    def plausible?(text)
      text.match?(/[\t\n\r \u3000]/) && text.match?(/\A[[:print:]\t\n\f\r]*\z/)
    end

    def confidence(score)
      [[0.5 + (score * 0.18), 0.99].min, 0.5].max
    end
    private_class_method :confidence

    def language_score(text, encoding, language)
      text = text[EVIDENCE]
      return 0.0 unless text

      evidence = text.delete("\x00-\x7F")

      ratio = ->(source, pattern) { source.scan(pattern).sum(&:length).fdiv(evidence.length) }
      if language == :western
        return 0.2 + ratio.call(text, WESTERN) * 1.6 + ratio.call(evidence, LATIN) * 0.4
      end

      score = 0.2 + ratio.call(evidence, CJK_PUNCTUATION) * 0.9 + evidence.count(COMMON.fetch(language)).fdiv(evidence.length)
      score += ratio.call(evidence, EVERYDAY.fetch(encoding == Encoding::ISO_2022_JP ? Encoding::EUC_JP : encoding)) * (language == :korean ? 1.3 : 1.2)
      score -= ratio.call(text, LONELY) * 1.5
      score += ratio.call(evidence, KANA) * 2.5 + ratio.call(evidence, HALFWIDTH_KANA) * 0.6 if language == :japanese
      score
    end
    private_class_method :language_score
  end
end
