#!/usr/bin/env bash
# 录屏/演示后核对：把主链工单的证据链从库里逐项查出来
# 用法：bash scripts/verify-demo.sh [订单ID]   默认 5002
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ORDER_ID="${1:-5002}"

if [ -f "$ROOT/deploy/.env" ]; then
  # shellcheck disable=SC1090
  . "$ROOT/deploy/.env"
fi
: "${MYSQL_ROOT_PASSWORD:?缺少 MYSQL_ROOT_PASSWORD（deploy/.env）}"

Q() {
  ( cd "$ROOT/deploy" && docker compose exec -T mysql \
      mysql --default-character-set=utf8mb4 -uroot -p"$MYSQL_ROOT_PASSWORD" -N -B imer_dispatch -e "$1" 2>/dev/null )
}

echo "===== 主链工单 $ORDER_ID ====="
Q "select concat_ws(' | ', order_no, status, ifnull(technician_id,'-')) from work_order where id=$ORDER_ID;"

echo
echo "===== 状态流转时间轴（上→下） ====="
Q "select concat_ws(' | ', from_status, '->', to_status, ifnull(client,'-'), ifnull(operator_name,'-'), created_at)
   from order_status_log where order_id=$ORDER_ID order by id;"

echo
echo "===== 派工记录（含改派原因） ====="
Q "select concat_ws(' | ', assign_type, ifnull(from_tech_id,'-'), '->', to_tech_id, ifnull(reason,''), ifnull(score,''), created_at)
   from order_assignment where order_id in ($ORDER_ID, 5005) order by id;"

echo
echo "===== 打卡记录（db 偏差/状态/审核） ====="
Q "select concat_ws(' | ', status, 'dev=', deviation_m, 'm', 'acc=', ifnull(accuracy_m,'-'), 'mock=', ifnull(mock_location,'-'), ifnull(audit_status,'-'), ifnull(audit_by,'-'), ifnull(audit_remark,'-'), checkin_at)
   from order_checkin where order_id=$ORDER_ID order by id;"

echo
echo "===== 留证照片 ====="
Q "select concat_ws(' | ', photo_type, shot_at, coalesce(shot_lng,'-'), coalesce(shot_lat,'-'), left(watermark_text, 60))
   from order_photo where order_id=$ORDER_ID order by id;"

echo
echo "===== 客户签名 ====="
Q "select concat_ws(' | ', customer_name, signed_at, sign_ip, left(user_agent, 40))
   from order_signature where order_id=$ORDER_ID order by id;"

echo
echo "===== 收费（重点看 pay_no / pay_status） ====="
Q "select concat_ws(' | ', 'door=', door_fee, 'mat=', material_fee, 'total=', total_fee, pay_method, pay_status, 'payNo=', ifnull(pay_no,'NULL'), 'ch=', ifnull(pay_channel,'-'), 'cash=', ifnull(cash_receiver,'-'), ifnull(paid_at,'-'))
   from order_charge where order_id=$ORDER_ID order by id;"

echo
echo "===== 完工后是否自动生成回访 ====="
Q "select concat_ws(' | ', id, status, ifnull(due_at,'-'), ifnull(score,'-')) from revisit where order_id=$ORDER_ID;"

echo
echo "（以上空白 = 该项尚未落库）"
