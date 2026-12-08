require 'minitest/autorun'
require 'tmpdir'
require 'json'
require_relative '../lib/cbeta'

class CBETATest < Minitest::Test
  def test_cbeta
    assert_equal '【太虛】', CBETA.new.get_canon_symbol('TX')
    assert_equal 'GA0008', CBETA.get_work_id_from_linehead('GA009n0008_p0003a01')
    assert_equal 'GA/GA009/GA009n0008.xml', CBETA.linehead_to_xml_file_path('GA009n0008_p0003a01')
    assert_equal 'J/J36/J36nB348.xml', CBETA.linehead_to_xml_file_path('J36nB348_p0284c01')
    assert_equal 'CC001', CBETA.normalize_vol('CC1')
    
    assert_equal 1, CBETA.juan_across_vol('GA036', 'GA0037', 2)
    assert_equal 2, CBETA.juan_across_vol('GA037', 'GA0037', 2)
    assert_equal 2, CBETA.juan_across_vol('GA037', 'GA0037')
    assert_nil CBETA.juan_across_vol('T0001', 1)
  end
end

# CANON / WORK_PART 是 alternation, 必須自帶 non-capturing group,
# 否則插值後 ^ 只綁第一個選項、$ 只綁最後一個選項,
# 雙字母藏經編號 (CC, DA, GA, GB, HC, LC, TX, YP, ZS, ZW) 會變成「任意位置比對」。
class CanonRegexpTest < Minitest::Test
  def test_canon_id
    CBETA::SORT_ORDER.each do |canon|
      assert_match(CBETA::CANON_ID, canon, "#{canon} 應該是合法的藏經 ID")
    end
  end

  # 這些字串「含有」雙字母藏經編號, 但整體並不是藏經 ID
  def test_canon_id_not_matching_substring
    [
      'ZS0001 正史佛教資料類編',
      'TX0001 佛學常識',
      'META-INF',
      'tmpZW',
      'T0001'
    ].each do |s|
      refute_match(CBETA::CANON_ID, s, "#{s.inspect} 不應該被視為藏經 ID")
    end
  end

  def test_work_id
    %w[T0001 T0150A T0128a JA041 JB271 ZWa073 ZS0001 GA0008 HC00001].each do |s|
      assert_match(CBETA::WORK_ID, s, "#{s} 應該是合法的典籍編號")
    end
  end

  def test_work_id_not_matching_substring
    ['T', 'ZS', 'ZS0001 正史佛教資料類編', 'abcZWdef', 'T000111'].each do |s|
      refute_match(CBETA::WORK_ID, s, "#{s.inspect} 不應該被視為典籍編號")
    end
  end

  # CANON 加上 non-capturing group 之後, capture 編號不能位移
  def test_capture_group_numbering
    m = 'ZS01n0001_p0001a01'.match(/\A(#{CBETA::CANON})(\d{2,3})n(#{CBETA::WORK_PART})/)
    refute_nil m
    assert_equal 'ZS', m[1]
    assert_equal '01', m[2]
    assert_equal '0001', m[3]
  end

  def test_basename
    assert_match(/\A#{CBETA::BASENAME}\z/, 'GA010n0009')
    assert_match(/\A#{CBETA::BASENAME}\z/, 'ZS01n0001')
    assert_match(/\A#{CBETA::BASENAME}\z/, 'T25n1510a')
  end

  # 藏經 ID 的取出不受影響 (capture group 包在外面)
  def test_get_canon_id
    assert_equal 'ZS', CBETA.get_canon_id_from_work_id('ZS0001')
    assert_equal 'ZW', CBETA.get_canon_id_from_linehead('ZW12n0101_p0001a01')
    assert_equal 'GA', CBETA.get_canon_from_vol('GA009')
    assert_equal 'T', CBETA.get_canon_id_from_work_id('T0001')
    assert_equal 'HC', CBETA.get_canon_id_from_linehead('HC01n00001_p0001a01')
    assert_equal 'HC', CBETA.get_canon_id_from_work_id('HC00001')
  end
end

# CBETA 2026-11-26 會議決議（2027.R1 起生效）：
# 行首資訊經號與頁碼之間一律加底線；新增《海潮音》HC，經號五碼。
# 接受行首資訊的地方，新舊格式都要能接受。
class LineheadFormatTest < Minitest::Test
  def test_get_linehead
    assert_equal 'T01n0001_p0001a01', CBETA.get_linehead('T01n0001', '0001a01')
    assert_equal 'T25n1510ap0757b29', CBETA.get_linehead('T25n1510a', '0757b29')
    assert_equal 'T01n0001_p0001a01', CBETA.get_linehead('T01n0001', '0001a01', unified: true)
    assert_equal 'T25n1510a_p0757b29', CBETA.get_linehead('T25n1510a', '0757b29', unified: true)
    assert_equal 'T05n0220_p0001a01', CBETA.get_linehead('T05n0220a', '0001a01')
    assert_equal 'T05n0220_p0001a01', CBETA.get_linehead('T05n0220a', '0001a01', unified: true)
    assert_equal 'HC01n00001_p0001a01', CBETA.get_linehead('HC01n00001', '0001a01')
  end

  def test_get_work_id_from_linehead
    assert_equal 'T1510a', CBETA.get_work_id_from_linehead('T25n1510ap0757b29')
    assert_equal 'T0142a', CBETA.get_work_id_from_linehead('T02n0142a_p0863c17')
    assert_equal 'HC00001', CBETA.get_work_id_from_linehead('HC01n00001_p0001a01')
    assert_equal 'HC00001', CBETA.get_work_id_from_file_basename('HC01n00001')
  end

  def test_linehead_to_xml_file_path
    assert_equal 'HC/HC01/HC01n00001.xml', CBETA.linehead_to_xml_file_path('HC01n00001_p0001a01')
    assert_equal 'T/T02/T02n0142a.xml', CBETA.linehead_to_xml_file_path('T02n0142ap0863c17')
    assert_equal 'T/T02/T02n0142a.xml', CBETA.linehead_to_xml_file_path('T02n0142a_p0863c17')
  end

  def test_linehead_to_s
    assert_equal 'T85, no. 2838, p. 1291, a03', CBETA.linehead_to_s('T85n2838_p1291a03')
    assert_equal 'T02, no. 0142a, p. 0863, c17', CBETA.linehead_to_s('T02n0142ap0863c17')
    assert_equal 'T02, no. 0142a, p. 0863, c17', CBETA.linehead_to_s('T02n0142a_p0863c17')
    assert_equal 'HC01, no. 00001, p. 0001, a01', CBETA.linehead_to_s('HC01n00001_p0001a01')
  end

  def test_hc_canon
    assert_match(CBETA::CANON_ID, 'HC')
    assert_match(/\A#{CBETA::BASENAME}\z/, 'HC01n00001')
    assert_equal 'HC01', CBETA.normalize_vol('HC1')
    assert_equal 'HC', CBETA.get_canon_from_vol('HC01')
    assert_equal '海潮音', CBETA::Canon.new.get_canon_attr('HC', 'chinese_name')
    # SORT_ORDER 已有 26 個藏經，HC 排第 27 個，排序用編號超出 A-Z（'Z'.ord + 1 = '['）
    assert_equal '[', CBETA.get_sort_order_from_canon_id('HC')
  end
end

class GaijiTest < Minitest::Test
  def setup
    @gaiji = CBETA::Gaiji.new
  end

  def test_to_s
    refute_nil(@gaiji.to_s('CB00597'))
    refute_nil(@gaiji.to_s('CB00011')) # unicode, 通用字 都沒有
  end
end

class GaijiExternalDataTest < Minitest::Test
  def test_external_path
    Dir.mktmpdir do |dir|
      gaiji_path = File.join(dir, 'gaiji.json')
      File.write(gaiji_path, JSON.generate('CB99999' => { 'composition' => '[測-試]' }))
      g = CBETA::Gaiji.new(gaiji_path: gaiji_path)
      assert_equal '[測-試]', g.to_s('CB99999')
      refute g.key?('CB00001') # 外部資料取代內建 CB 缺字
      assert g.key?('SD-A5A9') # 悉曇仍使用內建資料
      assert_nil g.data_version # 外部資料未指定期別

      g = CBETA::Gaiji.new(gaiji_path: gaiji_path, data_version: 'test')
      assert_equal 'test', g.data_version
    end
  end

  def test_builtin_data_version
    assert_match(/\A\d{4}\.R\d\z/, CBETA::Gaiji::DATA_VERSION)
    assert_equal CBETA::Gaiji::DATA_VERSION, CBETA::Gaiji.new.data_version
    assert_equal CBETA::Gaiji::DATA_VERSION, CBETA::Gaiji.new(data_version: 'x').data_version
  end
end

class UnicodeServiceTest < Minitest::Test
  def setup
    @us = CBETA::UnicodeService.new
  end

  def test_level1
    assert @us.level1?('一')         # U+4E00, Unicode 1.1
    refute @us.level1?("\u{20000}")  # Ext B, Unicode 3.1
    refute @us.level1?(nil)
  end

  def test_level2
    assert @us.level2?("\u{20000}")  # Ext B, Unicode 3.1
    assert @us.level2?("\u{2CEA1}")  # Ext F, Unicode 10.0
    refute @us.level2?("\u{30000}")  # Ext G, Unicode 13.0
    refute @us.level2?(nil)
  end
end
