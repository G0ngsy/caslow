# 정기 지출 자동 등록 스케줄러
from apscheduler.schedulers.background import BackgroundScheduler
from datetime import datetime, timedelta, timezone
from database import supabase_admin
from routers.email_alert import send_daily_email_advice
from recurring_service import korean_today, process_rule

KST = timezone(timedelta(hours=9))
scheduler = BackgroundScheduler(timezone=KST)


def process_recurring_expenses():
    today = korean_today()
    print(f"[스케줄러] {today} 정기 지출 처리 시작")
    offset = 0
    while True:
        rows = supabase_admin.table("recurring_expenses").select("id") \
            .order("id").range(offset, offset + 499).execute().data
        for item in rows:
            try:
                process_rule(item["id"], today)
            except Exception as exc:
                print(f"[스케줄러] 정기 지출 처리 실패: {exc}")
        if len(rows) < 500:
            break
        offset += len(rows)
    print("[스케줄러] 정기 지출 처리 완료")


def start_scheduler():
    scheduler.add_job(process_recurring_expenses, trigger="cron", hour=0, minute=0,
                      id="recurring_expenses_job", coalesce=True, max_instances=1,
                      misfire_grace_time=3600)
    scheduler.add_job(process_recurring_expenses, trigger="date", run_date=datetime.now(KST),
                      id="recurring_startup_job")
    scheduler.add_job(send_daily_email_advice, trigger="cron", hour=10, minute=0,
                      id="daily_email_advice_job")
    scheduler.start()
    print("[스케줄러] 시작됨 - KST 자정 정기 지출 + 10시 이메일 알림")
