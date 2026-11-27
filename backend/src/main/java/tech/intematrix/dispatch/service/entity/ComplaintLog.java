package tech.intematrix.dispatch.service.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/** 追加式投诉处理记录，只插不改，保证处理过程可追溯。 */
@Data
@TableName("complaint_log")
public class ComplaintLog {
    @TableId(type = IdType.ASSIGN_ID)
    private Long id;
    private Long complaintId;
    private String fromStatus;
    private String toStatus;
    private String content;
    private Long operatorId;
    private String operatorName;
    private LocalDateTime createdAt;
}
