package tech.intematrix.dispatch.common;

import java.math.BigDecimal;

/**
 * 地理位置计算。
 * <p>
 * 打卡偏差一律由服务端计算，客户端上报的坐标只作为输入，不采信任何客户端算好的距离，
 * 否则师傅端改几行代码就能伪造"已到达现场"。
 */
public final class GeoUtils {

    /** 地球平均半径（米），WGS84 平均值 */
    private static final double EARTH_RADIUS_M = 6_371_008.8d;

    private GeoUtils() {
    }

    public static double distanceMeters(BigDecimal lng1, BigDecimal lat1, BigDecimal lng2, BigDecimal lat2) {
        if (lng1 == null || lat1 == null || lng2 == null || lat2 == null) {
            return Double.NaN;
        }
        return distanceMeters(lng1.doubleValue(), lat1.doubleValue(), lng2.doubleValue(), lat2.doubleValue());
    }

    /**
     * Haversine 球面距离。
     *
     * @return 两点间距离（米）
     */
    public static double distanceMeters(double lng1, double lat1, double lng2, double lat2) {
        double radLat1 = Math.toRadians(lat1);
        double radLat2 = Math.toRadians(lat2);
        double deltaLat = radLat2 - radLat1;
        double deltaLng = Math.toRadians(lng2 - lng1);

        double a = Math.sin(deltaLat / 2) * Math.sin(deltaLat / 2)
                + Math.cos(radLat1) * Math.cos(radLat2)
                * Math.sin(deltaLng / 2) * Math.sin(deltaLng / 2);
        double c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        return EARTH_RADIUS_M * c;
    }

    /** 判断坐标是否落在合法的经纬度区间，脏数据直接拒绝入库 */
    public static boolean isValidLngLat(BigDecimal lng, BigDecimal lat) {
        if (lng == null || lat == null) {
            return false;
        }
        double x = lng.doubleValue();
        double y = lat.doubleValue();
        return x >= -180 && x <= 180 && y >= -90 && y <= 90;
    }

    /** 距离的人类可读描述，用于日志与提示文案 */
    public static String describe(double meters) {
        if (Double.isNaN(meters)) {
            return "未知";
        }
        return meters >= 1000
                ? String.format("%.2f 公里", meters / 1000)
                : String.format("%.0f 米", meters);
    }
}
