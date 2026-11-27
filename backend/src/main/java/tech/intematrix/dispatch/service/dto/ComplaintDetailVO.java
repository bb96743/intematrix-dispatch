package tech.intematrix.dispatch.service.dto;

import lombok.Data;
import tech.intematrix.dispatch.service.entity.ComplaintLog;

import java.util.List;

@Data
public class ComplaintDetailVO {
    private ComplaintVO complaint;
    private List<ComplaintLog> records;
}
