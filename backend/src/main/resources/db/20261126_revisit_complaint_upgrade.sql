-- M4 回访投诉增量升级（适用于升级前已建 complaint/revisit 表的数据库）
-- 可重复执行；新库直接执行 schema.sql 即可，无需再跑本脚本。

SET @col_exists = (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'complaint' AND COLUMN_NAME = 'revisit_id'
);
SET @ddl = IF(@col_exists = 0,
  'ALTER TABLE complaint ADD COLUMN revisit_id bigint DEFAULT NULL COMMENT ''来源回访任务，空为人工登记'' AFTER complaint_no',
  'SELECT 1');
PREPARE upgrade_stmt FROM @ddl;
EXECUTE upgrade_stmt;
DEALLOCATE PREPARE upgrade_stmt;

SET @idx_exists = (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'complaint' AND INDEX_NAME = 'uk_revisit'
);
SET @ddl = IF(@idx_exists = 0,
  'ALTER TABLE complaint ADD UNIQUE KEY uk_revisit (revisit_id)',
  'SELECT 1');
PREPARE upgrade_stmt FROM @ddl;
EXECUTE upgrade_stmt;
DEALLOCATE PREPARE upgrade_stmt;

CREATE TABLE IF NOT EXISTS complaint_log (
  id            bigint       NOT NULL,
  complaint_id  bigint       NOT NULL,
  from_status   varchar(16)           DEFAULT NULL,
  to_status     varchar(16)  NOT NULL,
  content       varchar(500) NOT NULL COMMENT '登记/受理/处理结果/关闭说明',
  operator_id   bigint                DEFAULT NULL,
  operator_name varchar(64)  NOT NULL,
  created_at    datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_complaint_time (complaint_id, created_at)
) ENGINE = InnoDB COMMENT ='投诉处理记录';

-- 修正旧种子中把 sys_user.id 误写成 technician.id 的回访记录。
UPDATE revisit r
JOIN work_order o ON o.id = r.order_id
SET r.technician_id = o.technician_id
WHERE r.technician_id <> o.technician_id;

INSERT IGNORE INTO complaint_log
  (id, complaint_id, from_status, to_status, content, operator_id, operator_name, created_at)
VALUES
  (58011, 5801, NULL, 'PENDING', '人工登记投诉：约定下午两点到，师傅到得晚，且未提前电话告知', 1002, '张客服', '2026-11-24 15:10:00'),
  (58012, 5801, 'PENDING', 'PROCESSING', '客服已受理，开始核实处理', 1002, '张客服', '2026-11-24 15:25:00');
