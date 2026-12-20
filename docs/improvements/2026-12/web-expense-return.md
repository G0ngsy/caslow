# 웹 지출 저장 후 장부 복귀 개선

> 작업일: 2026-12-20

## 문제
- 웹에서 거래 저장은 성공하지만 입력 화면에 머물렀다. 중복 저장 가능성이 있다.

## 원인
- `frontend/src/screens/ExpenseFormScreen.tsx`에서 저장 후 이동을 React Native Alert 확인 콜백에 의존했다.

## 수정
- Web에서 저장 성공 직후 기존 `navigateToLedger`를 직접 실행한다.
- Native에서는 기존 확인 안내를 유지한다.

## 검증
- [x] 배포 웹에서 11월 거래 저장 및 DB 반영 확인
- [x] TypeScript 검사
- [x] poly Vercel 미리보기에서 11월 1,000원 등록 후 자동 복귀 및 13,000원 합계 확인

## 결과
- 웹 저장 성공 후 선택 월로 자동 복귀하는 동작을 실제 미리보기에서 확인했다.

## Commit
- `2c9a88a` — fix: stabilize monthly ledger web return and budget alerts
