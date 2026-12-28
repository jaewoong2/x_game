-- 읽기 전용. 01~03 다음에 실행한다. 각 SELECT를 따로 조회할 수 있다.

-- 1. 두 판본을 비교한다. 36/64와 27/42가 기대값이다.
SELECT r.release_id,
       (SELECT count(*) FROM scenes s WHERE s.release_id=r.release_id) AS scene_count,
       (SELECT count(*) FROM choices c WHERE c.release_id=r.release_id) AS choice_count
FROM case_releases r WHERE r.variant_id='preview' ORDER BY r.package_version;

-- 2. 같은 도윤 DM 명령에 연결된 버튼은 두 개다.
SELECT c.scene_id,c.choice_id,t.body,c.action_def_id,c.module_id
FROM choices c JOIN line_texts t
 ON (c.release_id=t.release_id AND c.label_line_id=t.line_id AND t.locale='ko-KR')
WHERE c.release_id='rel_preview_1' AND c.action_def_id='ask_clock_dm' ORDER BY c.choice_id;

-- 3. 3개 근거 칸 중 offset만 후보 2개, 모두 독립 원출처 1개씩이다.
SELECT p.slot_id, count(o.source_id) AS options, count(DISTINCT s.origin_id) AS origins
FROM proof_slots p LEFT JOIN proof_options o
 USING(release_id,mission_id,step_id,slot_id)
LEFT JOIN sources s ON s.release_id=o.release_id AND s.source_id=o.source_id
WHERE p.release_id='rel_main_lab' AND p.mission_id='m_clock'
GROUP BY p.slot_id ORDER BY p.slot_id;

-- 4. 도윤 DM 자료를 지급하거나 근거로 쓰는 곳을 역으로 조회한다.
SELECT owner_module,from_kind,from_key,relation FROM content_refs
 WHERE release_id='rel_main_lab' AND to_kind='source' AND to_key='src_clock_dm'
 ORDER BY from_kind,from_key;

-- 5. m_queue를 제거할 때 같이 지우면 안 되는 외부 원글을 찾는다.
SELECT DISTINCT s.source_id, s.module_id AS owned_by
FROM dialogue_rules d JOIN rule_sources rs USING(release_id,rule_id)
JOIN sources s ON s.release_id=rs.release_id AND s.source_id=rs.source_id
WHERE d.release_id='rel_main_lab' AND d.module_id='m_queue' AND d.module_id<>s.module_id
ORDER BY s.source_id;

-- 6. 지급 키가 빠진 대화 규칙이 있으면 반려한다. 정상 표본은 0행.
SELECT r.release_id,r.rule_id FROM dialogue_rules r JOIN rule_sources g USING(release_id,rule_id)
 WHERE g.role='grant' AND r.once_key IS NULL;

-- 7. 활성 목록, 회차, 초안, 별도 보관 참조가 있으면 물리 정리를 멈춘다.
-- 매체 공유, 권리와 백업 정책은 서비스에서 추가 확인한다.
SELECT r.release_id,
 (SELECT count(*) FROM catalog c WHERE c.active_release_id=r.release_id) AS catalog_refs,
 (SELECT count(*) FROM runs u WHERE u.release_id=r.release_id) AS saved_runs,
 (SELECT count(*) FROM case_drafts d WHERE d.base_release_id=r.release_id) AS draft_refs,
 (SELECT count(*) FROM release_holds h WHERE h.release_id=r.release_id) AS explicit_holds
FROM case_releases r ORDER BY 1;
