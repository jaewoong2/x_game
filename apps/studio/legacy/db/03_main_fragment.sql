-- 본편 구조 일부. 게임 원고 전체가 아니며 승인하거나 시작할 수 없는 예제다.
-- 기존 선택 미션 계약 1.0의 항목을 정규화했다. 공개 글은 설명용 축약, 연도와 일부 시각은 표본값이다.
-- 역참조 예시는 질문·지급·후보·버튼 일부만 넣었다.
BEGIN;
INSERT INTO case_releases(release_id,case_id,variant_id,package_version,package_format,ruleset_version,content_digest,default_locale,policy_json) VALUES ('rel_main_lab', 'case01', 'main', 1, 'casepack-1', 'main_v1', '93847f816fe5c2d2aab64d89d4ade6e4263d6290c83d162d8459ac9e14961015', 'ko-KR', '{"charge":"confirmed_wrong_main_conclusion","hearts":5,"scope":"design_fragment"}');
INSERT INTO content_modules VALUES
  ('rel_main_lab', 'core', 'required'),
  ('rel_main_lab', 'alt_clock_dm', 'optional'),
  ('rel_main_lab', 'm_queue', 'optional');

INSERT INTO module_deps VALUES
  ('rel_main_lab', 'alt_clock_dm', 'core'),
  ('rel_main_lab', 'm_queue', 'core');

INSERT INTO scenes VALUES
  ('rel_main_lab', 'sc_clock_inquiry', 'core', '누가 올렸을까', FALSE),
  ('rel_main_lab', 'sc_server_reply', 'core', '서버의 시계', FALSE),
  ('rel_main_lab', 'sc_clock_dm', 'alt_clock_dm', '한쪽이 빠르다', FALSE),
  ('rel_main_lab', 'sc_clock_archive', 'core', '미래에 사는 사진', FALSE),
  ('rel_main_lab', 'sc_frame_choice', 'core', '빈 의자가 찍힌 이유', FALSE),
  ('rel_main_lab', 'sc_actor_choice', 'core', '사진 속 사람', FALSE),
  ('rel_main_lab', 'sc_queue_start', 'm_queue', '없어진 순서 하나', FALSE),
  ('rel_main_lab', 'sc_queue_sheet', 'm_queue', '두 곡 사이', FALSE),
  ('rel_main_lab', 'sc_queue_after', 'm_queue', '이름이 없는 한 줄', FALSE),
  ('rel_main_lab', 'sc_profile', 'core', '매일 밤 열한 시', FALSE);

INSERT INTO actors VALUES
  ('rel_main_lab', 'seo', 'core', '윤서하'),
  ('rel_main_lab', 'tae', 'core', '강태오'),
  ('rel_main_lab', 'doy', 'core', '한도윤'),
  ('rel_main_lab', 'na', 'core', '이나경'),
  ('rel_main_lab', 'me', 'core', '플레이어');

INSERT INTO accounts VALUES
  ('rel_main_lab', 'radio', 'core', '@radio'),
  ('rel_main_lab', 'tae', 'core', '@tae'),
  ('rel_main_lab', 'doy', 'core', '@doy'),
  ('rel_main_lab', 'na', 'core', '@na'),
  ('rel_main_lab', 'mine', 'core', '@mine');

INSERT INTO account_actors VALUES
  ('rel_main_lab', 'radio', 'seo', '2000-01-01T00:00:00+09:00', NULL),
  ('rel_main_lab', 'tae', 'tae', '2000-01-01T00:00:00+09:00', NULL),
  ('rel_main_lab', 'doy', 'doy', '2000-01-01T00:00:00+09:00', NULL),
  ('rel_main_lab', 'na', 'na', '2000-01-01T00:00:00+09:00', NULL),
  ('rel_main_lab', 'mine', 'me', '2000-01-01T00:00:00+09:00', NULL),
  ('rel_main_lab', 'radio', 'na', '2000-01-01T00:00:00+09:00', NULL),
  ('rel_main_lab', 'radio', 'tae', '2000-01-01T00:00:00+09:00', NULL);

INSERT INTO lines VALUES
  ('rel_main_lab', 'l_na_other', 'm_queue', 'public', 'na'),
  ('rel_main_lab', 'l_refuse', 'm_queue', 'public', 'na'),
  ('rel_main_lab', 'l_private_refuse', 'm_queue', 'private', 'na'),
  ('rel_main_lab', 'l_accept', 'm_queue', 'public', 'na'),
  ('rel_main_lab', 'l_accept_dm', 'm_queue', 'private', 'na'),
  ('rel_main_lab', 'l_redirect', 'm_queue', 'public', 'na'),
  ('rel_main_lab', 'l_guard', 'm_queue', 'private', 'na'),
  ('rel_main_lab', 'l_need', 'm_queue', 'private', 'na'),
  ('rel_main_lab', 'l_queue', 'm_queue', 'private', 'na'),
  ('rel_main_lab', 'l_deadline', 'm_queue', 'public', 'tae'),
  ('rel_main_lab', 'l_summary', 'm_queue', 'public', 'me'),
  ('rel_main_lab', 'l_overreach', 'm_queue', 'draft', 'me'),
  ('rel_main_lab', 'l_motive', 'm_queue', 'draft', 'me'),
  ('rel_main_lab', 'l_after', 'm_queue', 'private', 'na'),
  ('rel_main_lab', 'ln_offset', 'alt_clock_dm', 'private', 'doy'),
  ('rel_main_lab', 'ln_offset_help', 'alt_clock_dm', 'private', 'doy'),
  ('rel_main_lab', 'ln_delta', 'alt_clock_dm', 'public', 'me'),
  ('rel_main_lab', 'ln_s02_side', 'm_queue', 'ui', NULL),
  ('rel_main_lab', 'ln_s10_ask_doy', 'alt_clock_dm', 'ui', NULL),
  ('rel_main_lab', 'ln_s10_search_clock', 'core', 'ui', NULL),
  ('rel_main_lab', 'ln_s11_send_film', 'alt_clock_dm', 'ui', NULL),
  ('rel_main_lab', 'ln_s29_dm_na', 'm_queue', 'ui', NULL),
  ('rel_main_lab', 'ln_log', 'core', 'public', 'na'),
  ('rel_main_lab', 'ln_film', 'core', 'public', 'doy'),
  ('rel_main_lab', 'ln_clock-r1', 'core', 'public', 'doy'),
  ('rel_main_lab', 'ln_show', 'core', 'public', 'seo'),
  ('rel_main_lab', 'ln_award', 'core', 'public', 'tae');

INSERT INTO line_texts VALUES
  ('rel_main_lab', 'l_na_other', 'ko-KR', 1, '어떤 걸 확인하고 싶은 거야? 한 가지만 물어봐 줘.'),
  ('rel_main_lab', 'l_refuse', 'ko-KR', 1, '잠깐. 여기서 누군지 묻는 건 좀 아니지. 더는 대답 안 할게.'),
  ('rel_main_lab', 'l_private_refuse', 'ko-KR', 1, '디엠이라고 이름을 알려 줄 수는 없어.'),
  ('rel_main_lab', 'l_accept', 'ko-KR', 1, '사과해 줘서 고마워. 이름은 빼고, 편성 얘기만 하자.'),
  ('rel_main_lab', 'l_accept_dm', 'ko-KR', 1, '알겠어. 사람 얘기는 빼고 방송 얘기만 하자.'),
  ('rel_main_lab', 'l_redirect', 'ko-KR', 1, '편성표는 여기에 못 올려. 무슨 글 보고 묻는 건지 디엠으로 보내 줘.'),
  ('rel_main_lab', 'l_guard', 'ko-KR', 1, '아까 공개적으로 이름부터 물었잖아. 그 얘기부터 정리하고 싶어.'),
  ('rel_main_lab', 'l_need', 'ko-KR', 1, '어느 방송 얘기인지 헷갈려. 선곡 바꾼다는 글이랑 공모전 글, 둘 다 붙여 줄래?'),
  ('rel_main_lab', 'l_queue', 'ko-KR', 1, '이름은 가렸어. 오늘 최종 큐시트에서 인터뷰는 빠졌어. 그 얘기만 밖에 해 줘.'),
  ('rel_main_lab', 'l_deadline', 'ko-KR', 1, '공모전은 오늘 자정 마감이야. 내가 말할 건 그게 다야.'),
  ('rel_main_lab', 'l_summary', 'ko-KR', 1, '오늘 방송의 최종 편성표에서 인터뷰가 제외됐습니다.'),
  ('rel_main_lab', 'l_overreach', 'ko-KR', 1, '인터뷰 원본도 삭제됐습니다.'),
  ('rel_main_lab', 'l_motive', 'ko-KR', 1, '공모전 마감 때문에 방송이 취소됐습니다.'),
  ('rel_main_lab', 'l_after', 'ko-KR', 1, '아까 이름 안 쓰고 딱 한 줄만 올려 줬더라. 덕분에 그 사람한테 또 설명해 달라고 안 해도 됐어. 고마워.'),
  ('rel_main_lab', 'ln_offset', 'ko-KR', 1, '폰이 10시일 때 카메라는 10시 07분이야. 얼굴은 올리지 말아 줘.'),
  ('rel_main_lab', 'ln_offset_help', 'ko-KR', 1, '어떤 카메라야? 그 영상을 붙여 줘.'),
  ('rel_main_lab', 'ln_delta', 'ko-KR', 1, '두 시계의 차이는 7분입니다.'),
  ('rel_main_lab', 'ln_s02_side', 'ko-KR', 1, '선택 조사  ·  오늘 저녁의 방송국 글 보기'),
  ('rel_main_lab', 'ln_s10_ask_doy', 'ko-KR', 1, '도윤에게 DM으로 영상 보내고 시각 묻기'),
  ('rel_main_lab', 'ln_s10_search_clock', 'ko-KR', 1, '도윤의 지난 카메라 글 찾기'),
  ('rel_main_lab', 'ln_s11_send_film', 'ko-KR', 1, '도윤에게 DM으로 영상 보내기'),
  ('rel_main_lab', 'ln_s29_dm_na', 'ko-KR', 1, '나경에게 DM으로 두 글 붙여 편성 묻기'),
  ('rel_main_lab', 'ln_log', 'ko-KR', 1, '발행 기록 23:17, PC-02'),
  ('rel_main_lab', 'ln_film', 'ko-KR', 1, '주조정실 타임랩스'),
  ('rel_main_lab', 'ln_clock-r1', 'ko-KR', 1, '폰 10:00 / 카메라 10:07'),
  ('rel_main_lab', 'ln_show', 'ko-KR', 1, '선곡 변경 글'),
  ('rel_main_lab', 'ln_award', 'ko-KR', 1, '공모전 자정 마감');

INSERT INTO entries VALUES
  ('rel_main_lab', 'log', 'core', NULL, 'na', 'na', 'ln_log', '2026-10-13T23:21:00+09:00', '{"fixture":true}', '{}'),
  ('rel_main_lab', 'film', 'core', NULL, 'doy', 'doy', 'ln_film', '2026-10-13T23:22:00+09:00', '{"fixture":true}', '{}'),
  ('rel_main_lab', 'clock-r1', 'core', NULL, 'doy', 'doy', 'ln_clock-r1', '2026-10-08T22:00:00+09:00', '{"fixture":true}', '{}'),
  ('rel_main_lab', 'show', 'core', NULL, 'radio', 'seo', 'ln_show', '2026-10-13T21:38:00+09:00', '{"fixture":true}', '{}'),
  ('rel_main_lab', 'award', 'core', NULL, 'tae', 'tae', 'ln_award', '2026-10-13T20:08:00+09:00', '{"fixture":true}', '{}');

INSERT INTO facts VALUES
  ('rel_main_lab', 'f_publish', 'core', '서버 발행 기록', '해당 관찰만 사용'),
  ('rel_main_lab', 'f_frames', 'core', '주조정실 영상', '해당 관찰만 사용'),
  ('rel_main_lab', 'f_offset', 'core', '카메라가 7분 빠름', '해당 관찰만 사용'),
  ('rel_main_lab', 'f_withdraw', 'core', '서하가 인터뷰 동의 철회 가능성을 암시했다.', '이 글만으로 철회 여부나 제보자의 신원은 확정할 수 없다.'),
  ('rel_main_lab', 'f_deadline', 'core', '태오가 공지한 대학 라디오 공모전 마감은 자정이다.', '출품 완료, 출품작 내용, 누군가의 범행은 입증하지 않는다.'),
  ('rel_main_lab', 'f_removed', 'm_queue', '오늘 방송의 최종 큐시트에서 인터뷰가 제외됐다.', '실제 송출 여부나 원본 삭제, 제외한 사람의 동기는 알 수 없다.');

INSERT INTO origins VALUES
  ('rel_main_lab', 'o_log', 'core', '자료 log'),
  ('rel_main_lab', 'o_film', 'core', '자료 film'),
  ('rel_main_lab', 'o_doy_compare', 'core', '도윤의 같은 시계 측정'),
  ('rel_main_lab', 'o_show', 'core', '자료 show'),
  ('rel_main_lab', 'o_award', 'core', '자료 award'),
  ('rel_main_lab', 'o_queue', 'm_queue', '자료 src_queue');

INSERT INTO sources VALUES
  ('rel_main_lab', 'log', 'core', 'o_log', 'read', 'public', 'log', NULL),
  ('rel_main_lab', 'film', 'core', 'o_film', 'read', 'public', 'film', NULL),
  ('rel_main_lab', 'clock-r1', 'core', 'o_doy_compare', 'read', 'public', 'clock-r1', NULL),
  ('rel_main_lab', 'src_clock_dm', 'alt_clock_dm', 'o_doy_compare', 'grant', 'private', NULL, 'ln_delta'),
  ('rel_main_lab', 'show', 'core', 'o_show', 'read', 'public', 'show', NULL),
  ('rel_main_lab', 'award', 'core', 'o_award', 'read', 'public', 'award', NULL),
  ('rel_main_lab', 'src_queue', 'm_queue', 'o_queue', 'grant', 'private', NULL, 'l_summary');

INSERT INTO source_facts VALUES
  ('rel_main_lab', 'log', 'f_publish', 'fact'),
  ('rel_main_lab', 'film', 'f_frames', 'fact'),
  ('rel_main_lab', 'clock-r1', 'f_offset', 'fact'),
  ('rel_main_lab', 'src_clock_dm', 'f_offset', 'fact'),
  ('rel_main_lab', 'show', 'f_withdraw', 'lead'),
  ('rel_main_lab', 'award', 'f_deadline', 'fact'),
  ('rel_main_lab', 'src_queue', 'f_removed', 'fact');

INSERT INTO actor_knowledge VALUES
  ('rel_main_lab', 'doy', 'f_offset', '2026-10-08T22:00:00+09:00', 'direct', '{"dm":true}'),
  ('rel_main_lab', 'na', 'f_removed', '2026-10-13T22:00:00+09:00', 'direct', '{"dm":true}');

INSERT INTO action_defs VALUES
  ('rel_main_lab', 'ask_clock_dm', 'alt_clock_dm', 'ask', '{"channel":"dm","intent":"ask_clock_offset","recipient":"doy"}', '{}'),
  ('rel_main_lab', 'read_clock', 'core', 'open_record', '{"entry":"clock-r1"}', '{}'),
  ('rel_main_lab', 'open_queue', 'm_queue', 'enter_side', '{"mission":"m_queue"}', '{}'),
  ('rel_main_lab', 'ask_queue', 'm_queue', 'ask', '{"channel":"dm","intent":"ask_schedule_anon","recipient":"na"}', '{}');

INSERT INTO choices VALUES
  ('rel_main_lab', 's02_side', 'm_queue', 'sc_profile', 'ln_s02_side', 'open_queue', NULL, 20, '{}'),
  ('rel_main_lab', 's10_ask_doy', 'alt_clock_dm', 'sc_clock_inquiry', 'ln_s10_ask_doy', 'ask_clock_dm', NULL, 20, '{}'),
  ('rel_main_lab', 's10_search_clock', 'core', 'sc_clock_inquiry', 'ln_s10_search_clock', 'read_clock', NULL, 30, '{}'),
  ('rel_main_lab', 's11_send_film', 'alt_clock_dm', 'sc_server_reply', 'ln_s11_send_film', 'ask_clock_dm', NULL, 20, '{}'),
  ('rel_main_lab', 's29_dm_na', 'm_queue', 'sc_queue_start', 'ln_s29_dm_na', 'ask_queue', NULL, 20, '{}');

INSERT INTO content_refs VALUES
  ('rel_main_lab', 'm_queue', 'choice', 's02_side', 'dispatch', 'action', 'open_queue'),
  ('rel_main_lab', 'alt_clock_dm', 'choice', 's10_ask_doy', 'dispatch', 'action', 'ask_clock_dm'),
  ('rel_main_lab', 'core', 'choice', 's10_search_clock', 'dispatch', 'action', 'read_clock'),
  ('rel_main_lab', 'alt_clock_dm', 'choice', 's11_send_film', 'dispatch', 'action', 'ask_clock_dm'),
  ('rel_main_lab', 'm_queue', 'choice', 's29_dm_na', 'dispatch', 'action', 'ask_queue'),
  ('rel_main_lab', 'core', 'proof_option', 'm_clock/step_clock/publish/log', 'accepts', 'source', 'log'),
  ('rel_main_lab', 'core', 'proof_option', 'm_clock/step_clock/frames/film', 'accepts', 'source', 'film'),
  ('rel_main_lab', 'core', 'proof_option', 'm_clock/step_clock/offset/clock-r1', 'accepts', 'source', 'clock-r1'),
  ('rel_main_lab', 'alt_clock_dm', 'proof_option', 'm_clock/step_clock/offset/src_clock_dm', 'accepts', 'source', 'src_clock_dm'),
  ('rel_main_lab', 'alt_clock_dm', 'dialogue_rule', 'r_clock_dm', 'grant', 'source', 'src_clock_dm'),
  ('rel_main_lab', 'alt_clock_dm', 'dialogue_rule', 'r_clock_dm', 'attach', 'source', 'film'),
  ('rel_main_lab', 'm_queue', 'dialogue_rule', 'r_queue', 'attach', 'source', 'show'),
  ('rel_main_lab', 'm_queue', 'dialogue_rule', 'r_queue', 'attach', 'source', 'award'),
  ('rel_main_lab', 'm_queue', 'dialogue_rule', 'r_queue', 'grant', 'source', 'src_queue');

INSERT INTO missions VALUES
  ('rel_main_lab', 'm_clock', 'core', 'main', '게시자 확인', '{"fixture_entry":true}', '{"confirm":"actor"}'),
  ('rel_main_lab', 'm_queue', 'm_queue', 'side', '빠진 인터뷰', '{"before_ending":true}', '{"accepted_line_id":"l_summary","affects_main_ending":false,"choice_line_ids":["l_overreach","l_summary","l_motive"],"once_key":"reward_queue_after","required_proofs":["show","award","src_queue"],"reward_line_id":"l_after","step_id":"s_explain"}');

INSERT INTO mission_steps VALUES
  ('rel_main_lab', 'm_clock', 'step_clock', 'sc_frame_choice', TRUE, 'clock_frame', 1, '{"actor":"tae","base":"23:17","frame":"23:24","offset_min":7}', '["두 시계를 비교한다.","카메라가 빠른 쪽이다."]'),
  ('rel_main_lab', 'm_queue', 's_read', 'sc_queue_start', TRUE, 'acquire_all', 1, '{"requires":["show","award"]}', '[]'),
  ('rel_main_lab', 'm_queue', 's_ask', 'sc_queue_start', FALSE, 'acquire_all', 1, '{"requires":["src_queue"]}', '[]'),
  ('rel_main_lab', 'm_queue', 's_explain', 'sc_queue_sheet', FALSE, 'submit_summary', 1, '{"requires":["show","award","src_queue"]}', '[]');

INSERT INTO step_routes VALUES
  ('rel_main_lab', 'm_queue', 'route_s_read', 'm_queue', 's_read', 'm_queue', 's_ask', 'read', 10, '{"all_read":["show","award"]}'),
  ('rel_main_lab', 'm_queue', 'route_s_ask', 'm_queue', 's_ask', 'm_queue', 's_explain', 'read', 10, '{"all_read":["src_queue"]}');

INSERT INTO proof_slots VALUES
  ('rel_main_lab', 'm_clock', 'step_clock', 'publish', 'f_publish', 'clock_group', 1),
  ('rel_main_lab', 'm_clock', 'step_clock', 'frames', 'f_frames', 'clock_group', 1),
  ('rel_main_lab', 'm_clock', 'step_clock', 'offset', 'f_offset', 'clock_group', 1);

INSERT INTO proof_options VALUES
  ('rel_main_lab', 'm_clock', 'step_clock', 'publish', 'f_publish', 'log', 'core'),
  ('rel_main_lab', 'm_clock', 'step_clock', 'frames', 'f_frames', 'film', 'core'),
  ('rel_main_lab', 'm_clock', 'step_clock', 'offset', 'f_offset', 'clock-r1', 'core'),
  ('rel_main_lab', 'm_clock', 'step_clock', 'offset', 'f_offset', 'src_clock_dm', 'alt_clock_dm');

INSERT INTO dialogue_rules VALUES
  ('rel_main_lab', 'r_clock_dm', 'alt_clock_dm', 'm_clock', 'step_clock', 'doy', 'doy', 'dm', 'ask_clock_offset', 70, '{}', 'ln_offset', 'ln_offset_help', '{}', 'grant_clock_dm'),
  ('rel_main_lab', 'r_refuse', 'm_queue', 'm_queue', 's_ask', 'na', 'na', 'comment', 'ask_identity', 100, '{"forbidden_flags":[],"required_flags":[]}', 'l_refuse', 'l_na_other', '{"clear_flags":[],"set_flags":["na_guarded"]}', NULL),
  ('rel_main_lab', 'r_private_refuse', 'm_queue', 'm_queue', 's_ask', 'na', 'na', 'dm', 'ask_identity', 100, '{"forbidden_flags":[],"required_flags":[]}', 'l_private_refuse', 'l_na_other', '{"clear_flags":[],"set_flags":[]}', NULL),
  ('rel_main_lab', 'r_apology', 'm_queue', 'm_queue', 's_ask', 'na', 'na', 'comment', 'apologize', 90, '{"forbidden_flags":[],"required_flags":["na_guarded"]}', 'l_accept', 'l_na_other', '{"clear_flags":["na_guarded"],"set_flags":[]}', NULL),
  ('rel_main_lab', 'r_dm_apology', 'm_queue', 'm_queue', 's_ask', 'na', 'na', 'dm', 'apologize', 90, '{"forbidden_flags":[],"required_flags":["na_guarded"]}', 'l_accept_dm', 'l_na_other', '{"clear_flags":["na_guarded"],"set_flags":[]}', NULL),
  ('rel_main_lab', 'r_redirect', 'm_queue', 'm_queue', 's_ask', 'na', 'na', 'comment', 'ask_schedule_anon', 70, '{"forbidden_flags":[],"required_flags":[]}', 'l_redirect', 'l_na_other', '{"clear_flags":[],"set_flags":[]}', NULL),
  ('rel_main_lab', 'r_guard', 'm_queue', 'm_queue', 's_ask', 'na', 'na', 'dm', 'ask_schedule_anon', 90, '{"forbidden_flags":[],"required_flags":["na_guarded"]}', 'l_guard', 'l_need', '{"clear_flags":[],"set_flags":[]}', NULL),
  ('rel_main_lab', 'r_queue', 'm_queue', 'm_queue', 's_ask', 'na', 'na', 'dm', 'ask_schedule_anon', 70, '{"forbidden_flags":["na_guarded"],"required_flags":[]}', 'l_queue', 'l_need', '{"clear_flags":[],"set_flags":[]}', 'grant_queue'),
  ('rel_main_lab', 'r_tae_dm', 'm_queue', 'm_queue', 's_ask', 'tae', 'tae', 'dm', 'ask_schedule_anon', 70, '{"forbidden_flags":[],"required_flags":[]}', 'l_deadline', 'l_deadline', '{"clear_flags":[],"set_flags":[]}', NULL),
  ('rel_main_lab', 'r_tae_comment', 'm_queue', 'm_queue', 's_ask', 'tae', 'tae', 'comment', 'ask_schedule_anon', 70, '{"forbidden_flags":[],"required_flags":[]}', 'l_deadline', 'l_deadline', '{"clear_flags":[],"set_flags":[]}', NULL);

INSERT INTO rule_sources VALUES
  ('rel_main_lab', 'r_clock_dm', 'grant', 'src_clock_dm'),
  ('rel_main_lab', 'r_clock_dm', 'attach', 'film'),
  ('rel_main_lab', 'r_queue', 'attach', 'show'),
  ('rel_main_lab', 'r_queue', 'attach', 'award'),
  ('rel_main_lab', 'r_queue', 'grant', 'src_queue');

COMMIT;
