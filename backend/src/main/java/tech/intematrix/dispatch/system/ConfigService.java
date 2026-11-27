package tech.intematrix.dispatch.system;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import tech.intematrix.dispatch.system.entity.SysConfig;
import tech.intematrix.dispatch.system.mapper.SysConfigMapper;

import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * 系统配置读取。阈值与权重不写死在代码里，客服可后台调整。
 */
@Service
@RequiredArgsConstructor
public class ConfigService {

    private final SysConfigMapper configMapper;

    public String getString(String key, String defaultValue) {
        SysConfig config = configMapper.selectOne(new LambdaQueryWrapper<SysConfig>()
                .eq(SysConfig::getConfigKey, key).last("LIMIT 1"));
        return config == null ? defaultValue : config.getConfigValue();
    }

    public double getDouble(String key, double defaultValue) {
        try {
            return Double.parseDouble(getString(key, String.valueOf(defaultValue)));
        } catch (NumberFormatException e) {
            return defaultValue;
        }
    }

    public int getInt(String key, int defaultValue) {
        return (int) getDouble(key, defaultValue);
    }

    public boolean getBoolean(String key, boolean defaultValue) {
        return Boolean.parseBoolean(getString(key, String.valueOf(defaultValue)));
    }

    public Map<String, String> all() {
        List<SysConfig> list = configMapper.selectList(null);
        return list.stream().collect(Collectors.toMap(SysConfig::getConfigKey, SysConfig::getConfigValue));
    }
}
