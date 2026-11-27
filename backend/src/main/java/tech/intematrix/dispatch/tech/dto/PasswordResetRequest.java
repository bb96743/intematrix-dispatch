package tech.intematrix.dispatch.tech.dto;

import jakarta.validation.constraints.Pattern;
import lombok.Data;

@Data
public class PasswordResetRequest {

    /** 留空则重置为默认口令 Tech@123 */
    @Pattern(regexp = "^$|^(?=.*[A-Za-z])(?=.*\\d)(?=.{8,32}$).*$", message = "密码需 8-32 位且同时包含字母和数字")
    private String password;
}
