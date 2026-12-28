-- 실습용. 01~03을 넣은 DB에서 한 연결로 실행한다. 마지막에 원복한다.
-- case01이 있는 목록에 새 사건을 붙이는 예시다. 공개 서버로 보내지 않는다.
BEGIN;
INSERT INTO game_cases VALUES ('case_new','새 사건 자리표시자');
INSERT INTO case_variants VALUES ('case_new','preview');
INSERT INTO catalog VALUES ('case_new','preview',NULL,FALSE,20,0);

INSERT INTO case_releases(release_id,case_id,variant_id,package_version,package_format,ruleset_version,content_digest,default_locale,policy_json)
 VALUES ('rel_new_preview','case_new','preview',1,'casepack-1','nav_v1','6285ac3bb999996ab20d8175dccb46c60595917a35324132c6b3741e53bddb71','ko-KR','{"scope":"navigation_only","heart_cost":0}');
INSERT INTO content_modules VALUES ('rel_new_preview', 'core', 'required');
INSERT INTO content_modules VALUES ('rel_new_preview', 'extra', 'optional');
INSERT INTO module_deps VALUES ('rel_new_preview', 'extra', 'core');
INSERT INTO scenes VALUES ('rel_new_preview', 'sc_start', 'core', '시작', FALSE);
INSERT INTO scenes VALUES ('rel_new_preview', 'sc_extra', 'extra', '선택 조사', FALSE);
INSERT INTO scenes VALUES ('rel_new_preview', 'sc_end', 'core', '마침', TRUE);
INSERT INTO lines VALUES ('rel_new_preview', 'ln_next', 'core', 'ui', NULL);
INSERT INTO line_texts VALUES ('rel_new_preview', 'ln_next', 'ko-KR', 1, '본편 진행');
INSERT INTO action_defs VALUES ('rel_new_preview', 'act_ch_next', 'core', 'navigate', '{"scope":"navigation_only"}', '{}');
INSERT INTO choices VALUES ('rel_new_preview', 'ch_next', 'core', 'sc_start', 'ln_next', 'act_ch_next', 'sc_end', 10, '{}');
INSERT INTO content_refs VALUES ('rel_new_preview', 'core', 'choice', 'ch_next', 'at', 'scene', 'sc_start');
INSERT INTO content_refs VALUES ('rel_new_preview', 'core', 'choice', 'ch_next', 'shows', 'line', 'ln_next');
INSERT INTO content_refs VALUES ('rel_new_preview', 'core', 'choice', 'ch_next', 'dispatch', 'action', 'act_ch_next');
INSERT INTO content_refs VALUES ('rel_new_preview', 'core', 'choice', 'ch_next', 'target', 'scene', 'sc_end');
INSERT INTO lines VALUES ('rel_new_preview', 'ln_side', 'extra', 'ui', NULL);
INSERT INTO line_texts VALUES ('rel_new_preview', 'ln_side', 'ko-KR', 1, '선택 조사 열기');
INSERT INTO action_defs VALUES ('rel_new_preview', 'act_ch_side', 'extra', 'enter_side', '{"scope":"navigation_only"}', '{}');
INSERT INTO choices VALUES ('rel_new_preview', 'ch_side', 'extra', 'sc_start', 'ln_side', 'act_ch_side', 'sc_extra', 20, '{}');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_side', 'at', 'scene', 'sc_start');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_side', 'shows', 'line', 'ln_side');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_side', 'dispatch', 'action', 'act_ch_side');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_side', 'target', 'scene', 'sc_extra');
INSERT INTO lines VALUES ('rel_new_preview', 'ln_back', 'extra', 'ui', NULL);
INSERT INTO line_texts VALUES ('rel_new_preview', 'ln_back', 'ko-KR', 1, '조사에서 돌아오기');
INSERT INTO action_defs VALUES ('rel_new_preview', 'act_ch_back', 'extra', 'exit_side', '{"scope":"navigation_only"}', '{}');
INSERT INTO choices VALUES ('rel_new_preview', 'ch_back', 'extra', 'sc_extra', 'ln_back', 'act_ch_back', 'sc_start', 10, '{}');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_back', 'at', 'scene', 'sc_extra');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_back', 'shows', 'line', 'ln_back');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_back', 'dispatch', 'action', 'act_ch_back');
INSERT INTO content_refs VALUES ('rel_new_preview', 'extra', 'choice', 'ch_back', 'target', 'scene', 'sc_start');
INSERT INTO outcomes VALUES ('rel_new_preview', 'end_demo', 'core', 1, '{"terminal_only":true}', 'sc_end');
-- 샘플 승인 기록이다. 실제 승인에서는 검사 결과와 판본 지문을 묶는다.
INSERT INTO release_approvals(release_id,case_id,variant_id,entry_scene_id,approved_by,report_ref)
 VALUES ('rel_new_preview','case_new','preview','sc_start','fixture_only','checks/new-case.md');

-- 신규 등록
UPDATE catalog SET active_release_id='rel_new_preview',start_enabled=TRUE,catalog_rev=1
 WHERE case_id='case_new' AND variant_id='preview' AND catalog_rev=0;
INSERT INTO catalog_history(case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,operator_id,request_id,reason)
 SELECT case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,'editor','new_1','신규 등록'
 FROM catalog WHERE case_id='case_new' AND variant_id='preview' AND catalog_rev=1;
SELECT case_id,active_release_id FROM catalog WHERE start_enabled ORDER BY sort_key,case_id,variant_id;
INSERT INTO runs(run_id,release_id,owner_id,start_request_id,scene_id,save_version,story_time,hearts)
 SELECT 'run_new_case',c.active_release_id,'tester','start_new_case',a.entry_scene_id,1,'2026-10-13T23:19:00+09:00',0
 FROM catalog c JOIN release_approvals a ON a.release_id=c.active_release_id
 WHERE c.case_id='case_new' AND c.variant_id='preview' AND c.start_enabled;

-- 시작 목록에서 내리기
UPDATE catalog SET active_release_id='rel_new_preview',start_enabled=FALSE,catalog_rev=2
 WHERE case_id='case_new' AND variant_id='preview' AND catalog_rev=1;
INSERT INTO catalog_history(case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,operator_id,request_id,reason)
 SELECT case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,'editor','new_2','시작 목록에서 내리기'
 FROM catalog WHERE case_id='case_new' AND variant_id='preview' AND catalog_rev=2;
SELECT case_id,active_release_id FROM catalog WHERE start_enabled ORDER BY sort_key,case_id,variant_id;
-- 이어하기는 시작 목록을 거치지 않는다. 두 회차 모두 정상 조회되어야 한다.
SELECT u.run_id,u.release_id,s.title FROM runs u JOIN scenes s USING(release_id,scene_id) ORDER BY u.run_id;

-- 다시 열기
UPDATE catalog SET active_release_id='rel_new_preview',start_enabled=TRUE,catalog_rev=3
 WHERE case_id='case_new' AND variant_id='preview' AND catalog_rev=2;
INSERT INTO catalog_history(case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,operator_id,request_id,reason)
 SELECT case_id,variant_id,catalog_rev,active_release_id,start_enabled,sort_key,'editor','new_3','다시 열기'
 FROM catalog WHERE case_id='case_new' AND variant_id='preview' AND catalog_rev=3;
SELECT case_id,active_release_id FROM catalog WHERE start_enabled ORDER BY sort_key,case_id,variant_id;
ROLLBACK;
