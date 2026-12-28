-- 한 연결에서 01~03 적재 뒤 실행하는 모의 변경. 끝에서 ROLLBACK 한다.
-- 시작점은 case01 / preview / catalog_rev=1, 표본 회차 run_old이다.
-- 운영 환경에서는 매 요청을 독립 트랜잭션으로 처리하고 갱신 행 1개와 요청 키를 확인한다.
BEGIN;
-- A. 기존 판본을 유지한 채 신규 시작만 축소판으로 바꾼다.
UPDATE catalog SET active_release_id='rel_preview_2',catalog_rev=catalog_rev+1
 WHERE case_id='case01' AND variant_id='preview' AND catalog_rev=1;
INSERT INTO catalog_history(case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,operator_id,request_id,reason)
 SELECT case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,'editor','pub_2','두 선택 모듈 제외'
 FROM catalog WHERE case_id='case01' AND variant_id='preview' AND catalog_rev=2;
INSERT INTO runs(run_id,release_id,owner_id,start_request_id,scene_id,save_version,story_time,hearts)
 SELECT 'run_new',c.active_release_id,'tester','start_2',a.entry_scene_id,1,'2026-10-13T23:19:00+09:00',0
 FROM catalog c JOIN release_approvals a ON a.release_id=c.active_release_id
 WHERE c.case_id='case01' AND c.variant_id='preview' AND c.start_enabled;
SELECT run_id, release_id, scene_id FROM runs ORDER BY run_id;
-- B. 사건 내리기. 두 회차 모두 남지만 신규 시작 대상은 0건이다.
UPDATE catalog SET start_enabled=FALSE,catalog_rev=catalog_rev+1
 WHERE case_id='case01' AND variant_id='preview' AND catalog_rev=2;
INSERT INTO catalog_history(case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,operator_id,request_id,reason)
 SELECT case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,'editor','hide_3','신규 시작 차단'
 FROM catalog WHERE case_id='case01' AND variant_id='preview' AND catalog_rev=3;
SELECT count(*) AS new_start_candidates FROM catalog WHERE case_id='case01' AND variant_id='preview' AND start_enabled;
SELECT u.run_id,u.release_id,s.title FROM runs u JOIN scenes s USING(release_id,scene_id) ORDER BY u.run_id;
-- C. 옛 승인판으로 다시 열어도 run_new는 축소판에 고정한다.
UPDATE catalog SET active_release_id='rel_preview_1',start_enabled=TRUE,catalog_rev=catalog_rev+1
 WHERE case_id='case01' AND variant_id='preview' AND catalog_rev=3;
INSERT INTO catalog_history(case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,operator_id,request_id,reason)
 SELECT case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,'editor','restore_4','원판 재공개'
 FROM catalog WHERE case_id='case01' AND variant_id='preview' AND catalog_rev=4;
SELECT c.active_release_id AS for_new_runs,u.run_id,u.release_id AS pinned_release
 FROM catalog c CROSS JOIN runs u WHERE c.case_id='case01' AND c.variant_id='preview' ORDER BY u.run_id;
ROLLBACK;
