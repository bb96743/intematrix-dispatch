package tech.intematrix.dispatch.tech.dto;

import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class PasswordResetRequest {

    /** 留空则重置为默认口令 Tech@123 */
    @Size(min = 6, max = 32, message = "密码长度需在 6~32 位")
    private String password;
}
