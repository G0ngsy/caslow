from datetime import datetime, timedelta, timezone

from database import supabase_admin
from graph_rag import graph_rag


def korean_today():
    return datetime.now(timezone(timedelta(hours=9))).date()


def process_rule(rule_id, today=None):
    today = today or korean_today()
    result = supabase_admin.rpc("process_recurring_expense", {
        "p_rule_id": str(rule_id), "p_today": today.isoformat(),
    }).execute()
    for expense in result.data or []:
        if graph_rag:
            try:
                graph_rag.sync_expense(expense)
            except Exception as exc:
                print(f"[정기 지출] Neo4j 동기화 실패: {exc}")
    return result.data or []
