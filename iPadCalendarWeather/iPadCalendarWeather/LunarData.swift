// 自动生成：1900-2100 农历年数据表（来源 ICU / CLDR，与 Web 版 Intl 结果一致）
// monthDays: 12 或 13 个月的天数（29/30），下标 0 = 正月；有闰月时闰月紧随 leapMonth 之后
struct LunarYearData {
    let leapMonth: Int      // 0 表示无闰月
    let monthDays: [Int]
}

let lunarYearTable: [LunarYearData] = [
    LunarYearData(leapMonth: 8, monthDays: [29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30]), // 1900
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29]), // 1901
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30]), // 1902
    LunarYearData(leapMonth: 5, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30]), // 1903
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29]), // 1904
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30]), // 1905
    LunarYearData(leapMonth: 4, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29, 30]), // 1906
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 1907
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30]), // 1908
    LunarYearData(leapMonth: 2, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30]), // 1909
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29]), // 1910
    LunarYearData(leapMonth: 6, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30]), // 1911
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30]), // 1912
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30]), // 1913
    LunarYearData(leapMonth: 5, monthDays: [30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 1914
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29]), // 1915
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 1916
    LunarYearData(leapMonth: 3, monthDays: [30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29]), // 1917
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30]), // 1918
    LunarYearData(leapMonth: 7, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30]), // 1919
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30]), // 1920
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 1921
    LunarYearData(leapMonth: 6, monthDays: [30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 1922
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 1923
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29]), // 1924
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30]), // 1925
    LunarYearData(leapMonth: 0, monthDays: [29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 1926
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30]), // 1927
    LunarYearData(leapMonth: 2, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30]), // 1928
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30]), // 1929
    LunarYearData(leapMonth: 6, monthDays: [29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29]), // 1930
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 1931
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 1932
    LunarYearData(leapMonth: 5, monthDays: [29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30]), // 1933
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30]), // 1934
    LunarYearData(leapMonth: 0, monthDays: [29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 1935
    LunarYearData(leapMonth: 3, monthDays: [30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29]), // 1936
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29]), // 1937
    LunarYearData(leapMonth: 7, monthDays: [30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30]), // 1938
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 1939
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 1940
    LunarYearData(leapMonth: 6, monthDays: [30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 1941
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30]), // 1942
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 1943
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30]), // 1944
    LunarYearData(leapMonth: 0, monthDays: [29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30]), // 1945
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30]), // 1946
    LunarYearData(leapMonth: 2, monthDays: [30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30]), // 1947
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 1948
    LunarYearData(leapMonth: 7, monthDays: [30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 1949
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29]), // 1950
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30]), // 1951
    LunarYearData(leapMonth: 5, monthDays: [29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30]), // 1952
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 30]), // 1953
    LunarYearData(leapMonth: 0, monthDays: [29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30]), // 1954
    LunarYearData(leapMonth: 3, monthDays: [30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30]), // 1955
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30]), // 1956
    LunarYearData(leapMonth: 8, monthDays: [30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 29]), // 1957
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 1958
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29]), // 1959
    LunarYearData(leapMonth: 6, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29]), // 1960
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30]), // 1961
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 1962
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29]), // 1963
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30]), // 1964
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29]), // 1965
    LunarYearData(leapMonth: 3, monthDays: [30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29]), // 1966
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29, 30]), // 1967
    LunarYearData(leapMonth: 7, monthDays: [29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30]), // 1968
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 1969
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30]), // 1970
    LunarYearData(leapMonth: 5, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30]), // 1971
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30]), // 1972
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30]), // 1973
    LunarYearData(leapMonth: 4, monthDays: [30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30]), // 1974
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30]), // 1975
    LunarYearData(leapMonth: 8, monthDays: [30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 1976
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29]), // 1977
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 1978
    LunarYearData(leapMonth: 6, monthDays: [30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29]), // 1979
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30]), // 1980
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30]), // 1981
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30]), // 1982
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 1983
    LunarYearData(leapMonth: 10, monthDays: [30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 1984
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 1985
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 29]), // 1986
    LunarYearData(leapMonth: 7, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29, 29]), // 1987
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 1988
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30]), // 1989
    LunarYearData(leapMonth: 5, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30]), // 1990
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30]), // 1991
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 1992
    LunarYearData(leapMonth: 3, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 1993
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 1994
    LunarYearData(leapMonth: 8, monthDays: [29, 30, 30, 29, 30, 29, 30, 30, 29, 29, 30, 29, 30]), // 1995
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 29]), // 1996
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 1997
    LunarYearData(leapMonth: 5, monthDays: [30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30, 29]), // 1998
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29]), // 1999
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29]), // 2000
    LunarYearData(leapMonth: 4, monthDays: [30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 2001
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 2002
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30]), // 2003
    LunarYearData(leapMonth: 2, monthDays: [29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30]), // 2004
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 2005
    LunarYearData(leapMonth: 7, monthDays: [30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30]), // 2006
    LunarYearData(leapMonth: 0, monthDays: [29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30]), // 2007
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30]), // 2008
    LunarYearData(leapMonth: 5, monthDays: [30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30]), // 2009
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 2010
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 2011
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 30, 29, 30, 30, 29, 29, 30, 29, 30, 29]), // 2012
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30]), // 2013
    LunarYearData(leapMonth: 9, monthDays: [29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30]), // 2014
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 29]), // 2015
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30]), // 2016
    LunarYearData(leapMonth: 6, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30]), // 2017
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30]), // 2018
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30]), // 2019
    LunarYearData(leapMonth: 4, monthDays: [29, 30, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 2020
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29]), // 2021
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30]), // 2022
    LunarYearData(leapMonth: 2, monthDays: [29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30]), // 2023
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 2024
    LunarYearData(leapMonth: 6, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29]), // 2025
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 30]), // 2026
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29]), // 2027
    LunarYearData(leapMonth: 5, monthDays: [30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29]), // 2028
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29]), // 2029
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29]), // 2030
    LunarYearData(leapMonth: 3, monthDays: [29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 2031
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30]), // 2032
    LunarYearData(leapMonth: 11, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29, 30]), // 2033
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30]), // 2034
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30]), // 2035
    LunarYearData(leapMonth: 6, monthDays: [30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 2036
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30]), // 2037
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29]), // 2038
    LunarYearData(leapMonth: 5, monthDays: [30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 29]), // 2039
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29]), // 2040
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30]), // 2041
    LunarYearData(leapMonth: 2, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30]), // 2042
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30]), // 2043
    LunarYearData(leapMonth: 7, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30]), // 2044
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 2045
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 2046
    LunarYearData(leapMonth: 5, monthDays: [30, 29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 2047
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29]), // 2048
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30, 29]), // 2049
    LunarYearData(leapMonth: 3, monthDays: [29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 2050
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 29, 30, 30, 29, 30, 30, 30]), // 2051
    LunarYearData(leapMonth: 8, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 30]), // 2052
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30]), // 2053
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30]), // 2054
    LunarYearData(leapMonth: 6, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 2055
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30]), // 2056
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 29, 30, 30, 29, 29, 30, 29]), // 2057
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 29]), // 2058
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 30, 29, 30, 30, 30, 29]), // 2059
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29]), // 2060
    LunarYearData(leapMonth: 3, monthDays: [30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29]), // 2061
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29]), // 2062
    LunarYearData(leapMonth: 7, monthDays: [30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 2063
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 2064
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30]), // 2065
    LunarYearData(leapMonth: 5, monthDays: [29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30]), // 2066
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 2067
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30]), // 2068
    LunarYearData(leapMonth: 4, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30]), // 2069
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30]), // 2070
    LunarYearData(leapMonth: 8, monthDays: [30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30]), // 2071
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30]), // 2072
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 30, 29, 30, 29, 29, 30, 29, 30, 29]), // 2073
    LunarYearData(leapMonth: 6, monthDays: [30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29]), // 2074
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30]), // 2075
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 29, 30, 30, 29, 30, 29]), // 2076
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 30, 30, 29, 30, 29]), // 2077
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30]), // 2078
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30]), // 2079
    LunarYearData(leapMonth: 3, monthDays: [30, 29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30]), // 2080
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30]), // 2081
    LunarYearData(leapMonth: 7, monthDays: [29, 30, 30, 30, 29, 29, 30, 29, 30, 29, 29, 30, 30]), // 2082
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 30, 29, 30, 29, 30, 29, 30, 29, 30, 29]), // 2083
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30]), // 2084
    LunarYearData(leapMonth: 5, monthDays: [29, 30, 29, 29, 30, 30, 29, 30, 30, 29, 30, 29, 30]), // 2085
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 30, 29, 30, 30, 29]), // 2086
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30]), // 2087
    LunarYearData(leapMonth: 4, monthDays: [29, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 29]), // 2088
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 29, 29, 30, 29, 30, 30, 29]), // 2089
    LunarYearData(leapMonth: 8, monthDays: [30, 30, 30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 29]), // 2090
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29]), // 2091
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 30, 29, 30, 29, 30, 29, 30, 29]), // 2092
    LunarYearData(leapMonth: 6, monthDays: [29, 30, 30, 29, 30, 29, 30, 30, 29, 30, 29, 30, 29]), // 2093
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 30, 29, 30, 30, 29, 30, 30, 29, 30]), // 2094
    LunarYearData(leapMonth: 0, monthDays: [29, 30, 29, 29, 30, 29, 30, 29, 30, 30, 30, 29]), // 2095
    LunarYearData(leapMonth: 4, monthDays: [30, 29, 30, 29, 29, 30, 29, 29, 30, 30, 30, 29, 30]), // 2096
    LunarYearData(leapMonth: 0, monthDays: [30, 29, 30, 29, 29, 29, 30, 29, 30, 30, 29, 30]), // 2097
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 29, 29, 30, 29, 30, 29, 30]), // 2098
    LunarYearData(leapMonth: 2, monthDays: [30, 30, 29, 30, 30, 29, 29, 30, 29, 29, 30, 29, 30]), // 2099
    LunarYearData(leapMonth: 0, monthDays: [30, 30, 29, 30, 29, 30, 29, 30, 29, 29, 30, 29]), // 2100
]
