import Foundation
import CoreLocation

// MARK: - 城市

struct City: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let lat: Double
    let lon: Double

    init(name: String, lat: Double, lon: Double) {
        self.id = name
        self.name = name
        self.lat = lat
        self.lon = lon
    }
}

let cityGroups: [CityGroup] = [
    CityGroup(province: "北京", cities: [City(name: "北京", lat: 39.9042, lon: 116.4074)]),
    CityGroup(province: "天津", cities: [City(name: "天津", lat: 39.3434, lon: 117.3616)]),
    CityGroup(province: "河北", cities: [City(name: "石家庄", lat: 38.0455, lon: 114.5025), City(name: "唐山", lat: 39.6351, lon: 118.1754), City(name: "秦皇岛", lat: 39.9425, lon: 119.5866), City(name: "邯郸", lat: 36.6123, lon: 114.4907), City(name: "邢台", lat: 37.0682, lon: 114.5089), City(name: "保定", lat: 38.8677, lon: 115.4823), City(name: "张家口", lat: 40.8119, lon: 114.8841), City(name: "承德", lat: 40.9762, lon: 117.9392), City(name: "沧州", lat: 38.3106, lon: 116.8575), City(name: "廊坊", lat: 39.5239, lon: 116.7044), City(name: "衡水", lat: 37.7351, lon: 115.666)]),
    CityGroup(province: "山西", cities: [City(name: "太原", lat: 37.857, lon: 112.5492), City(name: "大同", lat: 40.0903, lon: 113.2953), City(name: "阳泉", lat: 37.8612, lon: 113.5833), City(name: "长治", lat: 36.1911, lon: 113.1136), City(name: "晋城", lat: 35.4976, lon: 112.8513), City(name: "朔州", lat: 39.3313, lon: 112.4334), City(name: "晋中", lat: 37.6965, lon: 112.7365), City(name: "运城", lat: 35.0228, lon: 111.004), City(name: "忻州", lat: 38.4177, lon: 112.7335), City(name: "临汾", lat: 36.0842, lon: 111.518), City(name: "吕梁", lat: 37.5244, lon: 111.1343)]),
    CityGroup(province: "内蒙古", cities: [City(name: "呼和浩特", lat: 40.8183, lon: 111.6708), City(name: "包头", lat: 40.6582, lon: 109.8404), City(name: "乌海", lat: 39.6737, lon: 106.8256), City(name: "赤峰", lat: 42.2753, lon: 118.9568), City(name: "通辽", lat: 43.6174, lon: 122.2631), City(name: "鄂尔多斯", lat: 39.8172, lon: 109.9903), City(name: "呼伦贝尔", lat: 49.2153, lon: 119.7582), City(name: "巴彦淖尔", lat: 40.7574, lon: 107.417), City(name: "乌兰察布", lat: 41.0341, lon: 113.1145), City(name: "兴安", lat: 46.0763, lon: 122.0703), City(name: "锡林郭勒", lat: 43.944, lon: 116.091), City(name: "阿拉善", lat: 38.8448, lon: 105.7064)]),
    CityGroup(province: "辽宁", cities: [City(name: "沈阳", lat: 41.7968, lon: 123.4291), City(name: "大连", lat: 38.9146, lon: 121.6186), City(name: "鞍山", lat: 41.1106, lon: 122.9956), City(name: "抚顺", lat: 41.876, lon: 123.9211), City(name: "本溪", lat: 41.2979, lon: 123.7705), City(name: "丹东", lat: 40.1243, lon: 124.383), City(name: "锦州", lat: 41.1193, lon: 121.1357), City(name: "营口", lat: 40.6674, lon: 122.2352), City(name: "阜新", lat: 42.0118, lon: 121.649), City(name: "辽阳", lat: 41.2694, lon: 123.1815), City(name: "盘锦", lat: 41.1245, lon: 122.0696), City(name: "铁岭", lat: 42.2906, lon: 123.8443), City(name: "朝阳", lat: 41.5768, lon: 120.4512), City(name: "葫芦岛", lat: 40.7556, lon: 120.8564)]),
    CityGroup(province: "吉林", cities: [City(name: "长春", lat: 43.8868, lon: 125.3245), City(name: "吉林", lat: 43.8436, lon: 126.553), City(name: "四平", lat: 43.1703, lon: 124.3708), City(name: "辽源", lat: 42.9027, lon: 125.1453), City(name: "通化", lat: 41.7212, lon: 125.9365), City(name: "白山", lat: 41.9425, lon: 126.4278), City(name: "松原", lat: 45.1182, lon: 124.8236), City(name: "白城", lat: 45.619, lon: 122.8411), City(name: "延边", lat: 42.9048, lon: 129.5132)]),
    CityGroup(province: "黑龙江", cities: [City(name: "哈尔滨", lat: 45.757, lon: 126.6425), City(name: "齐齐哈尔", lat: 47.3421, lon: 123.9579), City(name: "鸡西", lat: 45.3, lon: 130.976), City(name: "鹤岗", lat: 47.3321, lon: 130.2775), City(name: "双鸭山", lat: 46.6434, lon: 131.1573), City(name: "大庆", lat: 46.5907, lon: 125.1127), City(name: "伊春", lat: 47.7248, lon: 128.8994), City(name: "佳木斯", lat: 46.8096, lon: 130.3616), City(name: "七台河", lat: 45.7713, lon: 131.0156), City(name: "牡丹江", lat: 44.583, lon: 129.6186), City(name: "黑河", lat: 50.2496, lon: 127.499), City(name: "绥化", lat: 46.6374, lon: 126.9929), City(name: "大兴安岭", lat: 52.3353, lon: 124.7115)]),
    CityGroup(province: "上海", cities: [City(name: "上海", lat: 31.2304, lon: 121.4737)]),
    CityGroup(province: "江苏", cities: [City(name: "南京", lat: 32.0415, lon: 118.7674), City(name: "无锡", lat: 31.5747, lon: 120.3017), City(name: "徐州", lat: 34.2618, lon: 117.1848), City(name: "常州", lat: 31.7728, lon: 119.947), City(name: "苏州", lat: 31.2994, lon: 120.6196), City(name: "南通", lat: 32.0162, lon: 120.8646), City(name: "连云港", lat: 34.6, lon: 119.1788), City(name: "淮安", lat: 33.5975, lon: 119.0213), City(name: "盐城", lat: 33.3776, lon: 120.14), City(name: "扬州", lat: 32.3932, lon: 119.421), City(name: "镇江", lat: 32.2044, lon: 119.4528), City(name: "泰州", lat: 32.4849, lon: 119.9152), City(name: "宿迁", lat: 33.963, lon: 118.2752)]),
    CityGroup(province: "浙江", cities: [City(name: "杭州", lat: 30.2875, lon: 120.1536), City(name: "宁波", lat: 29.8684, lon: 121.5498), City(name: "温州", lat: 28.0006, lon: 120.6721), City(name: "嘉兴", lat: 30.7627, lon: 120.7509), City(name: "湖州", lat: 30.8672, lon: 120.1024), City(name: "绍兴", lat: 29.9971, lon: 120.5821), City(name: "金华", lat: 29.0895, lon: 119.6495), City(name: "衢州", lat: 28.9417, lon: 118.8726), City(name: "舟山", lat: 30.016, lon: 122.1069), City(name: "台州", lat: 28.6614, lon: 121.4286), City(name: "丽水", lat: 28.452, lon: 119.9218)]),
    CityGroup(province: "安徽", cities: [City(name: "合肥", lat: 31.8612, lon: 117.283), City(name: "芜湖", lat: 31.3263, lon: 118.3765), City(name: "蚌埠", lat: 32.9397, lon: 117.3632), City(name: "淮南", lat: 32.6476, lon: 117.0183), City(name: "马鞍山", lat: 31.6894, lon: 118.5079), City(name: "淮北", lat: 33.9717, lon: 116.7947), City(name: "铜陵", lat: 30.9299, lon: 117.8166), City(name: "安庆", lat: 30.5088, lon: 117.0436), City(name: "黄山", lat: 29.7092, lon: 118.3173), City(name: "滁州", lat: 32.3036, lon: 118.3163), City(name: "阜阳", lat: 32.897, lon: 115.8197), City(name: "宿州", lat: 33.6339, lon: 116.9841), City(name: "六安", lat: 31.7529, lon: 116.5077), City(name: "亳州", lat: 33.8693, lon: 115.7829), City(name: "池州", lat: 30.656, lon: 117.4892), City(name: "宣城", lat: 30.9457, lon: 118.758)]),
    CityGroup(province: "福建", cities: [City(name: "福州", lat: 26.0753, lon: 119.3062), City(name: "厦门", lat: 24.4905, lon: 118.1102), City(name: "莆田", lat: 25.431, lon: 119.0076), City(name: "三明", lat: 26.2654, lon: 117.635), City(name: "泉州", lat: 24.9089, lon: 118.5894), City(name: "漳州", lat: 24.5109, lon: 117.6618), City(name: "南平", lat: 26.6356, lon: 118.1785), City(name: "龙岩", lat: 25.0916, lon: 117.0298), City(name: "宁德", lat: 26.6592, lon: 119.5271)]),
    CityGroup(province: "江西", cities: [City(name: "南昌", lat: 28.6765, lon: 115.8922), City(name: "景德镇", lat: 29.2926, lon: 117.2147), City(name: "萍乡", lat: 27.6229, lon: 113.8522), City(name: "九江", lat: 29.712, lon: 115.9928), City(name: "新余", lat: 27.8108, lon: 114.9308), City(name: "鹰潭", lat: 28.2386, lon: 117.0338), City(name: "赣州", lat: 25.851, lon: 114.9403), City(name: "吉安", lat: 27.1117, lon: 114.9864), City(name: "宜春", lat: 27.8043, lon: 114.3911), City(name: "抚州", lat: 27.9839, lon: 116.3584), City(name: "上饶", lat: 28.4444, lon: 117.9712)]),
    CityGroup(province: "山东", cities: [City(name: "济南", lat: 36.6758, lon: 117.0009), City(name: "青岛", lat: 36.083, lon: 120.3552), City(name: "淄博", lat: 36.8149, lon: 118.0476), City(name: "枣庄", lat: 34.8564, lon: 117.558), City(name: "东营", lat: 37.4346, lon: 118.6647), City(name: "烟台", lat: 37.5393, lon: 121.3914), City(name: "潍坊", lat: 36.7092, lon: 119.1071), City(name: "济宁", lat: 35.4154, lon: 116.5872), City(name: "泰安", lat: 36.195, lon: 117.1291), City(name: "威海", lat: 37.5097, lon: 122.1164), City(name: "日照", lat: 35.4286, lon: 119.4612), City(name: "临沂", lat: 35.0653, lon: 118.3264), City(name: "德州", lat: 37.454, lon: 116.3074), City(name: "聊城", lat: 36.456, lon: 115.9804), City(name: "滨州", lat: 37.3835, lon: 118.017), City(name: "菏泽", lat: 35.2465, lon: 115.4694)]),
    CityGroup(province: "河南", cities: [City(name: "郑州", lat: 34.758, lon: 113.6654), City(name: "开封", lat: 34.797, lon: 114.3414), City(name: "洛阳", lat: 34.663, lon: 112.4345), City(name: "平顶山", lat: 33.7352, lon: 113.3077), City(name: "安阳", lat: 36.1034, lon: 114.3525), City(name: "鹤壁", lat: 35.7482, lon: 114.2954), City(name: "新乡", lat: 35.3026, lon: 113.884), City(name: "焦作", lat: 35.239, lon: 113.2383), City(name: "濮阳", lat: 35.7682, lon: 115.0413), City(name: "许昌", lat: 34.023, lon: 113.8261), City(name: "漯河", lat: 33.5759, lon: 114.0264), City(name: "三门峡", lat: 34.7773, lon: 111.1941), City(name: "南阳", lat: 32.9991, lon: 112.5409), City(name: "商丘", lat: 34.4371, lon: 115.6505), City(name: "信阳", lat: 32.1233, lon: 114.075), City(name: "周口", lat: 33.6204, lon: 114.6497), City(name: "驻马店", lat: 32.9802, lon: 114.0247), City(name: "济源", lat: 35.0904, lon: 112.59)]),
    CityGroup(province: "湖北", cities: [City(name: "武汉", lat: 30.5844, lon: 114.2986), City(name: "黄石", lat: 30.2201, lon: 115.077), City(name: "十堰", lat: 32.6469, lon: 110.7879), City(name: "宜昌", lat: 30.7026, lon: 111.2908), City(name: "襄阳", lat: 32.0424, lon: 112.1441), City(name: "鄂州", lat: 30.3965, lon: 114.8906), City(name: "荆门", lat: 31.0354, lon: 112.2043), City(name: "孝感", lat: 30.9264, lon: 113.9267), City(name: "荆州", lat: 30.3269, lon: 112.2381), City(name: "黄冈", lat: 30.4477, lon: 114.8794), City(name: "咸宁", lat: 29.8328, lon: 114.329), City(name: "随州", lat: 31.7175, lon: 113.3738), City(name: "恩施", lat: 30.2831, lon: 109.487), City(name: "仙桃", lat: 30.365, lon: 113.454), City(name: "潜江", lat: 30.4212, lon: 112.8969), City(name: "天门", lat: 30.6531, lon: 113.1659), City(name: "神农架", lat: 31.7444, lon: 110.6715)]),
    CityGroup(province: "湖南", cities: [City(name: "长沙", lat: 28.1941, lon: 112.9823), City(name: "株洲", lat: 27.8358, lon: 113.1517), City(name: "湘潭", lat: 27.8297, lon: 112.9441), City(name: "衡阳", lat: 26.9004, lon: 112.6077), City(name: "邵阳", lat: 27.2378, lon: 111.4692), City(name: "岳阳", lat: 29.3703, lon: 113.1329), City(name: "常德", lat: 29.0402, lon: 111.6913), City(name: "张家界", lat: 29.1274, lon: 110.4799), City(name: "益阳", lat: 28.5701, lon: 112.355), City(name: "郴州", lat: 25.7936, lon: 113.0321), City(name: "永州", lat: 26.4345, lon: 111.608), City(name: "怀化", lat: 27.5501, lon: 109.9782), City(name: "娄底", lat: 27.7281, lon: 112.0085), City(name: "湘西", lat: 28.3143, lon: 109.7397)]),
    CityGroup(province: "广东", cities: [City(name: "广州", lat: 23.1252, lon: 113.2806), City(name: "韶关", lat: 24.8013, lon: 113.5915), City(name: "深圳", lat: 22.547, lon: 114.0859), City(name: "珠海", lat: 22.225, lon: 113.554), City(name: "汕头", lat: 23.371, lon: 116.7085), City(name: "佛山", lat: 23.0288, lon: 113.1227), City(name: "江门", lat: 22.5904, lon: 113.0949), City(name: "湛江", lat: 21.2749, lon: 110.365), City(name: "茂名", lat: 21.6598, lon: 110.9192), City(name: "肇庆", lat: 23.0515, lon: 112.4725), City(name: "惠州", lat: 23.0794, lon: 114.4126), City(name: "梅州", lat: 24.2991, lon: 116.1176), City(name: "汕尾", lat: 22.7745, lon: 115.3642), City(name: "河源", lat: 23.7463, lon: 114.6978), City(name: "阳江", lat: 21.8592, lon: 111.9751), City(name: "清远", lat: 23.685, lon: 113.0512), City(name: "东莞", lat: 23.0462, lon: 113.7463), City(name: "中山", lat: 22.5211, lon: 113.3824), City(name: "潮州", lat: 23.6617, lon: 116.6323), City(name: "揭阳", lat: 23.5438, lon: 116.3557), City(name: "云浮", lat: 22.9298, lon: 112.0444)]),
    CityGroup(province: "广西", cities: [City(name: "南宁", lat: 22.824, lon: 108.32), City(name: "柳州", lat: 24.3146, lon: 109.4117), City(name: "桂林", lat: 25.2742, lon: 110.2991), City(name: "梧州", lat: 23.4748, lon: 111.2976), City(name: "北海", lat: 21.4733, lon: 109.1193), City(name: "防城港", lat: 21.6146, lon: 108.3455), City(name: "钦州", lat: 21.9671, lon: 108.6242), City(name: "贵港", lat: 23.0936, lon: 109.6021), City(name: "玉林", lat: 22.6314, lon: 110.1544), City(name: "百色", lat: 23.8977, lon: 106.6163), City(name: "贺州", lat: 24.4141, lon: 111.5521), City(name: "河池", lat: 24.6959, lon: 108.0621), City(name: "来宾", lat: 23.7338, lon: 109.2298), City(name: "崇左", lat: 22.4041, lon: 107.3539)]),
    CityGroup(province: "海南", cities: [City(name: "海口", lat: 20.032, lon: 110.3312), City(name: "三亚", lat: 18.2479, lon: 109.5083), City(name: "三沙", lat: 16.831, lon: 112.3488), City(name: "儋州", lat: 19.5175, lon: 109.5768), City(name: "五指山", lat: 18.7769, lon: 109.5167), City(name: "琼海", lat: 19.246, lon: 110.4668), City(name: "文昌", lat: 19.613, lon: 110.754), City(name: "万宁", lat: 18.7962, lon: 110.3888), City(name: "东方", lat: 19.102, lon: 108.6538), City(name: "定安", lat: 19.685, lon: 110.3492), City(name: "屯昌", lat: 19.3629, lon: 110.1028), City(name: "澄迈", lat: 19.7371, lon: 110.0071), City(name: "临高", lat: 19.9083, lon: 109.6877), City(name: "白沙", lat: 19.2246, lon: 109.4526), City(name: "昌江", lat: 19.261, lon: 109.0534), City(name: "乐东", lat: 18.7476, lon: 109.1754), City(name: "陵水", lat: 18.505, lon: 110.0372), City(name: "保亭", lat: 18.6364, lon: 109.7024), City(name: "琼中", lat: 19.0356, lon: 109.84)]),
    CityGroup(province: "重庆", cities: [City(name: "重庆", lat: 29.563, lon: 106.5516)]),
    CityGroup(province: "四川", cities: [City(name: "成都", lat: 30.6595, lon: 104.0657), City(name: "自贡", lat: 29.3528, lon: 104.7734), City(name: "攀枝花", lat: 26.5804, lon: 101.716), City(name: "泸州", lat: 28.8891, lon: 105.4433), City(name: "德阳", lat: 31.128, lon: 104.3987), City(name: "绵阳", lat: 31.464, lon: 104.7417), City(name: "广元", lat: 32.4337, lon: 105.8298), City(name: "遂宁", lat: 30.5133, lon: 105.5713), City(name: "内江", lat: 29.5871, lon: 105.0661), City(name: "乐山", lat: 29.582, lon: 103.7613), City(name: "南充", lat: 30.7953, lon: 106.083), City(name: "眉山", lat: 30.0483, lon: 103.8318), City(name: "宜宾", lat: 28.7602, lon: 104.6308), City(name: "广安", lat: 30.4564, lon: 106.6334), City(name: "达州", lat: 31.2095, lon: 107.5023), City(name: "雅安", lat: 29.9877, lon: 103.001), City(name: "巴中", lat: 31.8588, lon: 106.7537), City(name: "资阳", lat: 30.1222, lon: 104.6419), City(name: "阿坝", lat: 31.8998, lon: 102.2214), City(name: "甘孜", lat: 30.0507, lon: 101.9638), City(name: "凉山", lat: 27.8868, lon: 102.2587)]),
    CityGroup(province: "贵州", cities: [City(name: "贵阳", lat: 26.5783, lon: 106.7135), City(name: "六盘水", lat: 26.5846, lon: 104.8467), City(name: "遵义", lat: 27.7066, lon: 106.9373), City(name: "安顺", lat: 26.2455, lon: 105.9322), City(name: "毕节", lat: 27.3017, lon: 105.285), City(name: "铜仁", lat: 27.7183, lon: 109.1916), City(name: "黔西南", lat: 25.0881, lon: 104.898), City(name: "黔东南", lat: 26.5834, lon: 107.9775), City(name: "黔南", lat: 26.2582, lon: 107.5172)]),
    CityGroup(province: "云南", cities: [City(name: "昆明", lat: 25.0406, lon: 102.7123), City(name: "曲靖", lat: 25.5016, lon: 103.7979), City(name: "玉溪", lat: 24.3505, lon: 102.5439), City(name: "保山", lat: 25.1118, lon: 99.1671), City(name: "昭通", lat: 27.337, lon: 103.7172), City(name: "丽江", lat: 26.8721, lon: 100.233), City(name: "普洱", lat: 22.7773, lon: 100.9723), City(name: "临沧", lat: 23.8866, lon: 100.087), City(name: "楚雄", lat: 25.042, lon: 101.546), City(name: "红河", lat: 23.3668, lon: 103.3842), City(name: "文山", lat: 23.3695, lon: 104.244), City(name: "西双版纳", lat: 22.0017, lon: 100.7979), City(name: "大理", lat: 25.5894, lon: 100.2257), City(name: "德宏", lat: 24.4367, lon: 98.5784), City(name: "怒江", lat: 25.8509, lon: 98.8543), City(name: "迪庆", lat: 27.8269, lon: 99.7065)]),
    CityGroup(province: "西藏", cities: [City(name: "拉萨", lat: 29.6604, lon: 91.1322), City(name: "日喀则", lat: 29.2675, lon: 88.8851), City(name: "昌都", lat: 31.1369, lon: 97.1785), City(name: "林芝", lat: 29.6547, lon: 94.3623), City(name: "山南", lat: 29.236, lon: 91.7665), City(name: "那曲", lat: 31.476, lon: 92.0602), City(name: "阿里", lat: 32.5032, lon: 80.1055)]),
    CityGroup(province: "陕西", cities: [City(name: "西安", lat: 34.2632, lon: 108.948), City(name: "铜川", lat: 34.9166, lon: 108.9796), City(name: "宝鸡", lat: 34.3693, lon: 107.1449), City(name: "咸阳", lat: 34.3334, lon: 108.7051), City(name: "渭南", lat: 34.4994, lon: 109.5029), City(name: "延安", lat: 36.5965, lon: 109.4908), City(name: "汉中", lat: 33.0777, lon: 107.0286), City(name: "榆林", lat: 38.2902, lon: 109.7412), City(name: "安康", lat: 32.6903, lon: 109.0293), City(name: "商洛", lat: 33.8683, lon: 109.9398)]),
    CityGroup(province: "甘肃", cities: [City(name: "兰州", lat: 36.058, lon: 103.8236), City(name: "嘉峪关", lat: 39.7865, lon: 98.2773), City(name: "金昌", lat: 38.5142, lon: 102.1879), City(name: "白银", lat: 36.5457, lon: 104.1736), City(name: "天水", lat: 34.5785, lon: 105.725), City(name: "武威", lat: 37.93, lon: 102.6347), City(name: "张掖", lat: 38.9329, lon: 100.4555), City(name: "平凉", lat: 35.5428, lon: 106.6847), City(name: "酒泉", lat: 39.744, lon: 98.5108), City(name: "庆阳", lat: 35.7342, lon: 107.6384), City(name: "定西", lat: 35.5796, lon: 104.6263), City(name: "陇南", lat: 33.3886, lon: 104.9294), City(name: "临夏", lat: 35.5994, lon: 103.212), City(name: "甘南", lat: 34.9864, lon: 102.911)]),
    CityGroup(province: "青海", cities: [City(name: "西宁", lat: 36.6232, lon: 101.7789), City(name: "海东", lat: 36.5029, lon: 102.1033), City(name: "海北", lat: 36.9594, lon: 100.9011), City(name: "黄南", lat: 35.5177, lon: 102.02), City(name: "海南", lat: 36.2804, lon: 100.6195), City(name: "果洛", lat: 34.4736, lon: 100.2421), City(name: "玉树", lat: 33.004, lon: 97.0085), City(name: "海西", lat: 37.3747, lon: 97.3708)]),
    CityGroup(province: "宁夏", cities: [City(name: "银川", lat: 38.4664, lon: 106.2782), City(name: "石嘴山", lat: 39.0133, lon: 106.3762), City(name: "吴忠", lat: 37.9862, lon: 106.1994), City(name: "固原", lat: 36.0046, lon: 106.2852), City(name: "中卫", lat: 37.515, lon: 105.1896)]),
    CityGroup(province: "新疆", cities: [City(name: "乌鲁木齐", lat: 43.7928, lon: 87.6177), City(name: "克拉玛依", lat: 45.5959, lon: 84.8739), City(name: "吐鲁番", lat: 42.9476, lon: 89.1841), City(name: "哈密", lat: 42.8332, lon: 93.5132), City(name: "昌吉", lat: 44.0146, lon: 87.304), City(name: "博尔塔拉", lat: 44.9033, lon: 82.0748), City(name: "巴音郭楞", lat: 41.7686, lon: 86.151), City(name: "阿克苏", lat: 41.1707, lon: 80.2651), City(name: "克孜勒苏", lat: 39.7134, lon: 76.1728), City(name: "喀什", lat: 39.4677, lon: 75.9891), City(name: "和田", lat: 37.1107, lon: 79.9253), City(name: "伊犁", lat: 43.9219, lon: 81.3179), City(name: "塔城", lat: 46.7463, lon: 82.9857), City(name: "阿勒泰", lat: 47.8484, lon: 88.1396), City(name: "石河子", lat: 44.3059, lon: 86.0411), City(name: "阿拉尔", lat: 40.5419, lon: 81.2859), City(name: "图木舒克", lat: 39.8673, lon: 79.078), City(name: "五家渠", lat: 44.1674, lon: 87.5269), City(name: "北屯", lat: 47.3532, lon: 87.8249), City(name: "铁门关", lat: 41.8273, lon: 85.5012), City(name: "双河", lat: 44.8405, lon: 82.3537), City(name: "可克达拉", lat: 43.6832, lon: 80.6358), City(name: "昆玉", lat: 37.208, lon: 79.2874), City(name: "胡杨河", lat: 44.6929, lon: 84.8276)]),
    CityGroup(province: "中国香港", cities: [City(name: "中国香港", lat: 22.3193, lon: 114.1694)]),
    CityGroup(province: "中国澳门", cities: [City(name: "中国澳门", lat: 22.1987, lon: 113.5439)]),
    CityGroup(province: "中国台湾", cities: [City(name: "中国台北", lat: 25.033, lon: 121.5654), City(name: "中国新北", lat: 25.012, lon: 121.4657), City(name: "中国桃园", lat: 24.9936, lon: 121.301), City(name: "中国台中", lat: 24.1477, lon: 120.6736), City(name: "中国台南", lat: 22.9999, lon: 120.227), City(name: "中国高雄", lat: 22.6273, lon: 120.3014), City(name: "中国基隆", lat: 25.1283, lon: 121.739), City(name: "中国新竹", lat: 24.8138, lon: 120.9675), City(name: "中国嘉义", lat: 23.4801, lon: 120.4491)]),
]

let presetCities: [City] = cityGroups.flatMap { $0.cities }

struct CityGroup: Identifiable {
    let province: String
    let cities: [City]
    var id: String { province }
}

// MARK: - 距离与就近城市（定位后用于把坐标反查成城市名）

enum CityLocator {
    static func distanceKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let r = 6371.0
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(sqrt(a))
    }

    static func nearest(lat: Double, lon: Double) -> City? {
        presetCities.min { a, b in
            distanceKm(lat1: lat, lon1: lon, lat2: a.lat, lon2: a.lon)
                < distanceKm(lat1: lat, lon1: lon, lat2: b.lat, lon2: b.lon)
        }
    }
}

// MARK: - 天气数据

struct ForecastDay {
    let name: String
    let text: String
    let icon: String
    let low: Int
    let high: Int
}

struct WeatherData {
    let temp: Int
    let feel: String
    let humidity: Int
    let pm25: Int?
    let condition: String
    let icon: String
    let wind: String
    let days: [ForecastDay]
}

// MARK: - Open-Meteo 响应模型

private struct ForecastResponse: Codable {
    let current: Current
    let daily: Daily
    struct Current: Codable {
        let temperature2m: Double
        let relativeHumidity2m: Int
        let apparentTemperature: Double
        let weatherCode: Int
        let windSpeed10m: Double
        let windDirection10m: Double
        enum CodingKeys: String, CodingKey {
            case temperature2m = "temperature_2m"
            case relativeHumidity2m = "relative_humidity_2m"
            case apparentTemperature = "apparent_temperature"
            case weatherCode = "weather_code"
            case windSpeed10m = "wind_speed_10m"
            case windDirection10m = "wind_direction_10m"
        }
    }
    struct Daily: Codable {
        let weatherCode: [Int]
        let temperature2mMax: [Double]
        let temperature2mMin: [Double]
        enum CodingKeys: String, CodingKey {
            case weatherCode = "weather_code"
            case temperature2mMax = "temperature_2m_max"
            case temperature2mMin = "temperature_2m_min"
        }
    }
}

private struct AirResponse: Codable {
    let current: Current
    struct Current: Codable {
        let pm2_5: Double
    }
}

// MARK: - WMO 天气代码映射

enum WeatherCode {
    static func map(_ code: Int) -> (String, String) {
        switch code {
        case 0:  return ("晴", "sun")
        case 1:  return ("大部晴朗", "sun")
        case 2:  return ("多云", "partly")
        case 3:  return ("阴", "cloud")
        case 45, 48: return ("雾", "fog")
        case 51, 53, 55, 56, 57: return ("小雨", "rain")
        case 61: return ("小雨", "rain")
        case 63: return ("中雨", "rain")
        case 65: return ("大雨", "rain")
        case 66, 67: return ("冻雨", "rain")
        case 71: return ("小雪", "snow")
        case 73: return ("中雪", "snow")
        case 75: return ("大雪", "snow")
        case 77: return ("雪粒", "snow")
        case 80, 81, 82: return ("阵雨", "rain")
        case 85, 86: return ("阵雪", "snow")
        case 95, 96, 99: return ("雷阵雨", "thunder")
        default: return ("多云", "partly")
        }
    }

    static func windDirection(_ deg: Double) -> String {
        let dirs = ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
        let idx = Int((deg.truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360) / 45.0 + 0.5) % 8
        return dirs[idx] + "风"
    }

    static func windLevel(_ kmh: Double) -> Int {
        let limits = [1.0, 5, 11, 19, 28, 38, 49, 61, 74, 88, 102, 117]
        var level = 0
        while level < limits.count && kmh >= limits[level] { level += 1 }
        return level
    }
}

// MARK: - 天气服务

@MainActor
final class WeatherStore: ObservableObject {
    @Published var city: City
    @Published var weather: WeatherData
    @Published var isLoading = false
    @Published var lastUpdated: Date?

    private let defaultsKey = "ipad-weather-city"
    private let customKey = "ipad-weather-custom"
    private var hasLiveData = false

    init() {
        let fallbackCity = presetCities.first(where: { $0.name == "东莞" }) ?? presetCities[0]
        var initial: City = fallbackCity
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode(City.self, from: data) {
            initial = saved
        }
        self.city = initial
        self.weather = WeatherStore.fallback(for: initial)
    }

    func selectCity(_ city: City) {
        self.city = city
        self.hasLiveData = false
        self.lastUpdated = nil
        if let data = try? JSONEncoder().encode(city) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
        Task { await load(resetToFallback: true) }
    }

    func load(resetToFallback: Bool = false) async {
        // 切城市时先用示例数据占位；日常自动刷新则保留上一份实况直到新数据返回
        if resetToFallback || !hasLiveData {
            weather = WeatherStore.fallback(for: city)
        }
        isLoading = true
        defer { isLoading = false }

        let q = "latitude=\(city.lat)&longitude=\(city.lon)&timezone=auto"
        let fURL = URL(string: "https://api.open-meteo.com/v1/forecast?\(q)&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m&daily=weather_code,temperature_2m_max,temperature_2m_min&forecast_days=3")!
        let aURL = URL(string: "https://air-quality-api.open-meteo.com/v1/air-quality?\(q)&current=pm2_5")!

        do {
            async let fReq = URLSession.shared.data(from: fURL)
            async let aReq = URLSession.shared.data(from: aURL)
            let (fData, _) = try await fReq
            let aData = (try? await aReq)?.0
            let f = try JSONDecoder().decode(ForecastResponse.self, from: fData)
            let pm = aData.flatMap { try? JSONDecoder().decode(AirResponse.self, from: $0) }
                .map { Int($0.current.pm2_5.rounded()) }
            let (cond, icon) = WeatherCode.map(f.current.weatherCode)
            let days = zip(zip(f.daily.weatherCode, f.daily.temperature2mMin), f.daily.temperature2mMax)
                .prefix(3)
                .enumerated()
                .map { entry in
                    let idx = entry.offset
                    let ((code, lo), hi) = entry.element
                    let (text, ic) = WeatherCode.map(code)
                    return ForecastDay(name: ["今天", "明天", "后天"][idx],
                                       text: text, icon: ic,
                                       low: Int(lo.rounded()), high: Int(hi.rounded()))
                }
            weather = WeatherData(
                temp: Int(f.current.temperature2m.rounded()),
                feel: String(format: "%.1f", f.current.apparentTemperature),
                humidity: f.current.relativeHumidity2m,
                pm25: pm,
                condition: cond,
                icon: icon,
                wind: WeatherCode.windDirection(f.current.windDirection10m)
                    + " \(WeatherCode.windLevel(f.current.windSpeed10m))级",
                days: Array(days)
            )
            hasLiveData = true
            lastUpdated = Date()
        } catch {
            // 保持上一份实况或离线示例数据
        }
    }

    /// 离线示例：基于城市 + 当天日期生成稳定数据
    static func fallback(for city: City) -> WeatherData {
        let seed = city.name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            + Calendar.current.component(.day, from: Date())
        let codes = [0, 1, 2, 3, 61, 80, 2, 0]
        let base = 14 + seed % 9
        let todayCode = codes[seed % codes.count]
        let days = (0..<3).map { i -> ForecastDay in
            let c = codes[(seed + i * 3) % codes.count]
            let (text, icon) = WeatherCode.map(c)
            return ForecastDay(name: ["今天", "明天", "后天"][i], text: text, icon: icon,
                               low: base - 5 + i, high: base + 3 + (seed + i) % 4)
        }
        let (cond, icon) = WeatherCode.map(todayCode)
        return WeatherData(
            temp: base,
            feel: String(format: "%.1f", Double(base) - 1.5),
            humidity: 45 + seed % 38,
            pm25: 28 + seed % 40,
            condition: cond,
            icon: icon,
            wind: WeatherCode.windDirection(Double(seed * 37 % 360))
                + " \(WeatherCode.windLevel(Double(8 + seed % 20)))级",
            days: days
        )
    }
}

// MARK: - 定位代理

final class LocationDelegate: NSObject, CLLocationManagerDelegate {
    var onLocation: ((CLLocation) -> Void)?
    var onError: (() -> Void)?

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last { onLocation?(loc) }
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        onError?()
    }
}
