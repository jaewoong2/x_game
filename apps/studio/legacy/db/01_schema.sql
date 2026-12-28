-- DEADFEED 설계 검토용 DDL. 빈 개발 DB의 전용 스키마를 가정한다.
-- PostgreSQL 대상. 스키마 생성, 권한 부여, 배포, 외부 연결을 포함하지 않는다.
-- 01~03 예제에 쓰는 키는 읽기 쉬운 영문 ID다. 이름은 서버가 검증한다.
-- 모든 판본 콘텐츠의 첫 키는 release_id, 모든 플레이 기록의 첫 키는 run_id다.
-- JSONB는 검수된 조건·효과·매개변수 전용이며 임의 스크립트를 저장하지 않는다.
BEGIN;

-- 1. 사건과 발행본. main과 preview는 독립적으로 배포한다.
CREATE TABLE game_cases (
  case_id varchar(64) PRIMARY KEY NOT NULL,
  internal_name text NOT NULL
);
CREATE TABLE case_variants (
  case_id varchar(64) NOT NULL REFERENCES game_cases(case_id),
  variant_id varchar(64) NOT NULL,
  PRIMARY KEY (case_id, variant_id)
);
CREATE TABLE case_releases (
  release_id varchar(64) PRIMARY KEY NOT NULL,
  case_id varchar(64) NOT NULL, variant_id varchar(64) NOT NULL,
  package_version integer NOT NULL CHECK (package_version > 0),
  package_format text NOT NULL, ruleset_version text NOT NULL,
  content_digest text NOT NULL, default_locale text NOT NULL,
  policy_json jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (case_id,variant_id,package_version),
  UNIQUE (case_id,variant_id,release_id),
  FOREIGN KEY (case_id,variant_id) REFERENCES case_variants(case_id,variant_id)
);
CREATE TABLE case_drafts (
  draft_id varchar(64) PRIMARY KEY NOT NULL, case_id varchar(64) NOT NULL,
  variant_id varchar(64) NOT NULL, base_release_id varchar(64),
  edit_rev bigint NOT NULL CHECK (edit_rev>=0), author_id text NOT NULL,
  draft_json jsonb NOT NULL, updated_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (case_id,variant_id) REFERENCES case_variants(case_id,variant_id),
  FOREIGN KEY (case_id,variant_id,base_release_id) REFERENCES case_releases(case_id,variant_id,release_id)
);
CREATE TABLE draft_changes (
  draft_id varchar(64) NOT NULL REFERENCES case_drafts(draft_id),
  edit_rev bigint NOT NULL, request_id varchar(64) NOT NULL, editor_id text NOT NULL,
  change_json jsonb NOT NULL, impact_json jsonb NOT NULL,
  changed_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (draft_id,edit_rev), UNIQUE (draft_id,request_id)
);

-- 2. 모듈이 자기 항목을 소유한다. 공개된 판본에는 선택한 모듈만 들어간다.
CREATE TABLE content_modules (
  release_id varchar(64) NOT NULL REFERENCES case_releases(release_id),
  module_id varchar(64) NOT NULL, kind text NOT NULL CHECK (kind IN ('required','optional')),
  PRIMARY KEY(release_id,module_id)
);
CREATE TABLE module_deps (
  release_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL, required_id varchar(64) NOT NULL,
  PRIMARY KEY(release_id,module_id,required_id), CHECK(module_id<>required_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id),
  FOREIGN KEY(release_id,required_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE scenes (
  release_id varchar(64) NOT NULL, scene_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  title text NOT NULL, is_terminal boolean NOT NULL, PRIMARY KEY(release_id,scene_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE actors (
  release_id varchar(64) NOT NULL, actor_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  name_ko text NOT NULL, PRIMARY KEY(release_id,actor_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE accounts (
  release_id varchar(64) NOT NULL, account_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  handle text NOT NULL, PRIMARY KEY(release_id,account_id), UNIQUE(release_id,handle),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE account_actors (
  release_id varchar(64) NOT NULL, account_id varchar(64) NOT NULL, actor_id varchar(64) NOT NULL,
  valid_from timestamptz NOT NULL, valid_to timestamptz,
  PRIMARY KEY(release_id,account_id,actor_id,valid_from),
  FOREIGN KEY(release_id,account_id) REFERENCES accounts(release_id,account_id),
  FOREIGN KEY(release_id,actor_id) REFERENCES actors(release_id,actor_id),
  CHECK(valid_to IS NULL OR valid_to>valid_from)
);
CREATE TABLE lines (
  release_id varchar(64) NOT NULL, line_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  visibility text NOT NULL CHECK(visibility IN ('public','private','draft','ui')),
  speaker_id varchar(64), PRIMARY KEY(release_id,line_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id),
  FOREIGN KEY(release_id,speaker_id) REFERENCES actors(release_id,actor_id)
);
CREATE TABLE line_texts (
  release_id varchar(64) NOT NULL, line_id varchar(64) NOT NULL, locale text NOT NULL,
  text_rev integer NOT NULL CHECK(text_rev>0), body text NOT NULL,
  PRIMARY KEY(release_id,line_id,locale), UNIQUE(release_id,line_id,locale,text_rev),
  FOREIGN KEY(release_id,line_id) REFERENCES lines(release_id,line_id)
);
CREATE TABLE media_variants (
  release_id varchar(64) NOT NULL, media_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  locale text NOT NULL, rendition text NOT NULL, media_rev integer NOT NULL CHECK(media_rev>0),
  line_id varchar(64) NOT NULL, text_rev integer NOT NULL,
  object_key text NOT NULL CHECK(object_key NOT LIKE '%://%' AND object_key NOT LIKE '%?%'),
  alt_or_caption text NOT NULL, rights_ref text NOT NULL,
  PRIMARY KEY(release_id,media_id,locale,rendition),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id),
  FOREIGN KEY(release_id,line_id,locale,text_rev) REFERENCES line_texts(release_id,line_id,locale,text_rev)
);
CREATE TABLE entries (
  release_id varchar(64) NOT NULL, entry_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  parent_id varchar(64), account_id varchar(64) NOT NULL, actor_id varchar(64) NOT NULL,
  line_id varchar(64) NOT NULL, published_at timestamptz NOT NULL,
  timeline_json jsonb NOT NULL, visible_when jsonb NOT NULL,
  PRIMARY KEY(release_id,entry_id), CHECK(parent_id IS NULL OR parent_id<>entry_id),
  FOREIGN KEY(release_id,parent_id) REFERENCES entries(release_id,entry_id),
  FOREIGN KEY(release_id,account_id) REFERENCES accounts(release_id,account_id),
  FOREIGN KEY(release_id,actor_id) REFERENCES actors(release_id,actor_id),
  FOREIGN KEY(release_id,line_id) REFERENCES lines(release_id,line_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);

-- 3. 표시 위치와 동작을 분리한다. preview에서만 target_scene_id로 이동을 재현한다.
CREATE TABLE action_defs (
  release_id varchar(64) NOT NULL, action_def_id varchar(64) NOT NULL,
  module_id varchar(64) NOT NULL, action_kind text NOT NULL,
  params_json jsonb NOT NULL, allowed_when jsonb NOT NULL,
  PRIMARY KEY(release_id,action_def_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE choices (
  release_id varchar(64) NOT NULL, choice_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  scene_id varchar(64) NOT NULL, label_line_id varchar(64) NOT NULL,
  action_def_id varchar(64) NOT NULL, target_scene_id varchar(64),
  sort_key integer NOT NULL, visible_when jsonb NOT NULL,
  PRIMARY KEY(release_id,choice_id), UNIQUE(release_id,scene_id,sort_key),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id),
  FOREIGN KEY(release_id,scene_id) REFERENCES scenes(release_id,scene_id),
  FOREIGN KEY(release_id,target_scene_id) REFERENCES scenes(release_id,scene_id),
  FOREIGN KEY(release_id,label_line_id) REFERENCES lines(release_id,line_id),
  FOREIGN KEY(release_id,action_def_id) REFERENCES action_defs(release_id,action_def_id)
);
CREATE INDEX choices_by_action ON choices(release_id,action_def_id);
CREATE INDEX choices_by_target ON choices(release_id,target_scene_id);
CREATE INDEX entries_by_parent ON entries(release_id,parent_id,published_at,entry_id);

-- 4. 판정의 최소 단위는 사실과 그 사실에 허용한 자료다.
CREATE TABLE facts (
  release_id varchar(64) NOT NULL, fact_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  statement text NOT NULL, inference_limit text NOT NULL,
  PRIMARY KEY(release_id,fact_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE actor_knowledge (
  release_id varchar(64) NOT NULL, actor_id varchar(64) NOT NULL, fact_id varchar(64) NOT NULL,
  known_from timestamptz NOT NULL, basis text NOT NULL, disclosure_json jsonb NOT NULL,
  PRIMARY KEY(release_id,actor_id,fact_id,known_from),
  FOREIGN KEY(release_id,actor_id) REFERENCES actors(release_id,actor_id),
  FOREIGN KEY(release_id,fact_id) REFERENCES facts(release_id,fact_id)
);
CREATE TABLE origins (
  release_id varchar(64) NOT NULL, origin_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  description text NOT NULL, PRIMARY KEY(release_id,origin_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE sources (
  release_id varchar(64) NOT NULL, source_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  origin_id varchar(64) NOT NULL, acquire text NOT NULL CHECK(acquire IN ('read','grant')),
  visibility text NOT NULL CHECK(visibility IN ('public','private')),
  entry_id varchar(64), summary_line_id varchar(64),
  PRIMARY KEY(release_id,source_id),
  FOREIGN KEY(release_id,entry_id) REFERENCES entries(release_id,entry_id),
  FOREIGN KEY(release_id,summary_line_id) REFERENCES lines(release_id,line_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id),
  FOREIGN KEY(release_id,origin_id) REFERENCES origins(release_id,origin_id),
  CHECK(acquire<>'read' OR entry_id IS NOT NULL)
);
CREATE TABLE source_facts (
  release_id varchar(64) NOT NULL, source_id varchar(64) NOT NULL, fact_id varchar(64) NOT NULL,
  assertion text NOT NULL CHECK(assertion IN ('lead','claim','fact')),
  PRIMARY KEY(release_id,source_id,fact_id),
  FOREIGN KEY(release_id,source_id) REFERENCES sources(release_id,source_id),
  FOREIGN KEY(release_id,fact_id) REFERENCES facts(release_id,fact_id)
);
CREATE TABLE missions (
  release_id varchar(64) NOT NULL, mission_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  kind text NOT NULL CHECK(kind IN ('main','side')), title text NOT NULL,
  start_when jsonb NOT NULL, complete_json jsonb NOT NULL,
  PRIMARY KEY(release_id,mission_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE TABLE mission_steps (
  release_id varchar(64) NOT NULL, mission_id varchar(64) NOT NULL, step_id varchar(64) NOT NULL,
  scene_id varchar(64) NOT NULL, is_start boolean NOT NULL, probe_kind text NOT NULL,
  probe_version integer NOT NULL CHECK(probe_version>0), judge_json jsonb NOT NULL,
  hint_json jsonb NOT NULL,
  PRIMARY KEY(release_id,mission_id,step_id),
  FOREIGN KEY(release_id,mission_id) REFERENCES missions(release_id,mission_id),
  FOREIGN KEY(release_id,scene_id) REFERENCES scenes(release_id,scene_id)
);
CREATE UNIQUE INDEX one_start ON mission_steps(release_id,mission_id) WHERE is_start;
CREATE TABLE step_routes (
  release_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL, route_id varchar(64) NOT NULL,
  from_mission varchar(64) NOT NULL, from_step varchar(64) NOT NULL,
  to_mission varchar(64) NOT NULL, to_step varchar(64) NOT NULL,
  event_kind text NOT NULL, priority integer NOT NULL, when_json jsonb NOT NULL,
  PRIMARY KEY(release_id,route_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id),
  FOREIGN KEY(release_id,from_mission,from_step) REFERENCES mission_steps(release_id,mission_id,step_id),
  FOREIGN KEY(release_id,to_mission,to_step) REFERENCES mission_steps(release_id,mission_id,step_id)
);
CREATE TABLE proof_slots (
  release_id varchar(64) NOT NULL, mission_id varchar(64) NOT NULL, step_id varchar(64) NOT NULL,
  slot_id varchar(64) NOT NULL, fact_id varchar(64) NOT NULL, independence_group varchar(64),
  min_count integer NOT NULL DEFAULT 1 CHECK(min_count>0),
  PRIMARY KEY(release_id,mission_id,step_id,slot_id),
  UNIQUE(release_id,mission_id,step_id,slot_id,fact_id),
  FOREIGN KEY(release_id,mission_id,step_id) REFERENCES mission_steps(release_id,mission_id,step_id),
  FOREIGN KEY(release_id,fact_id) REFERENCES facts(release_id,fact_id)
);
CREATE TABLE proof_options (
  release_id varchar(64) NOT NULL, mission_id varchar(64) NOT NULL, step_id varchar(64) NOT NULL,
  slot_id varchar(64) NOT NULL, fact_id varchar(64) NOT NULL, source_id varchar(64) NOT NULL,
  module_id varchar(64) NOT NULL,
  PRIMARY KEY(release_id,mission_id,step_id,slot_id,source_id),
  FOREIGN KEY(release_id,mission_id,step_id,slot_id,fact_id)
    REFERENCES proof_slots(release_id,mission_id,step_id,slot_id,fact_id),
  FOREIGN KEY(release_id,source_id,fact_id) REFERENCES source_facts(release_id,source_id,fact_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
CREATE INDEX proof_by_source ON proof_options(release_id,source_id);
CREATE TABLE dialogue_rules (
  release_id varchar(64) NOT NULL, rule_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  mission_id varchar(64) NOT NULL, step_id varchar(64) NOT NULL, actor_id varchar(64) NOT NULL,
  account_id varchar(64) NOT NULL, channel text NOT NULL CHECK(channel IN ('comment','dm')),
  intent text NOT NULL, priority integer NOT NULL, when_json jsonb NOT NULL,
  reply_line_id varchar(64) NOT NULL, fallback_line_id varchar(64) NOT NULL,
  effects_json jsonb NOT NULL, once_key varchar(64),
  PRIMARY KEY(release_id,rule_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id),
  FOREIGN KEY(release_id,mission_id,step_id) REFERENCES mission_steps(release_id,mission_id,step_id),
  FOREIGN KEY(release_id,actor_id) REFERENCES actors(release_id,actor_id),
  FOREIGN KEY(release_id,account_id) REFERENCES accounts(release_id,account_id),
  FOREIGN KEY(release_id,reply_line_id) REFERENCES lines(release_id,line_id),
  FOREIGN KEY(release_id,fallback_line_id) REFERENCES lines(release_id,line_id)
);
CREATE INDEX dialogue_lookup ON dialogue_rules(release_id,mission_id,step_id,actor_id,channel,intent,priority);
CREATE TABLE rule_sources (
  release_id varchar(64) NOT NULL, rule_id varchar(64) NOT NULL,
  role text NOT NULL CHECK(role IN ('attach','grant')), source_id varchar(64) NOT NULL,
  PRIMARY KEY(release_id,rule_id,role,source_id),
  FOREIGN KEY(release_id,rule_id) REFERENCES dialogue_rules(release_id,rule_id),
  FOREIGN KEY(release_id,source_id) REFERENCES sources(release_id,source_id)
);
CREATE TABLE outcomes (
  release_id varchar(64) NOT NULL, outcome_id varchar(64) NOT NULL, module_id varchar(64) NOT NULL,
  priority integer NOT NULL, when_json jsonb NOT NULL, scene_id varchar(64) NOT NULL,
  PRIMARY KEY(release_id,outcome_id), UNIQUE(release_id,priority),
  FOREIGN KEY(release_id,scene_id) REFERENCES scenes(release_id,scene_id),
  FOREIGN KEY(release_id,module_id) REFERENCES content_modules(release_id,module_id)
);
-- 빌더가 생성하는 역참조 색인. 정규 FK와 JSON 안의 참조를 모두 포함한다.
-- 복합키는 mission/step/slot처럼 구분자 / 로 이어 쓴다. 각 단일 ID에는 / 금지.
CREATE TABLE content_refs (
  release_id varchar(64) NOT NULL, owner_module varchar(64) NOT NULL,
  from_kind text NOT NULL, from_key text NOT NULL, relation text NOT NULL,
  to_kind text NOT NULL, to_key text NOT NULL,
  PRIMARY KEY(release_id,from_kind,from_key,relation,to_kind,to_key),
  FOREIGN KEY(release_id,owner_module) REFERENCES content_modules(release_id,module_id)
);
CREATE INDEX ref_inbound ON content_refs(release_id,to_kind,to_key);

-- 5. 활성 포인터는 검사와 승인을 마친 동일 사건·채널의 판본에만 연결된다.
CREATE TABLE release_approvals (
  release_id varchar(64) PRIMARY KEY NOT NULL,
  case_id varchar(64) NOT NULL, variant_id varchar(64) NOT NULL, entry_scene_id varchar(64) NOT NULL,
  approved_by text NOT NULL, report_ref text NOT NULL,
  approved_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(case_id,variant_id,release_id),
  FOREIGN KEY(case_id,variant_id,release_id) REFERENCES case_releases(case_id,variant_id,release_id),
  FOREIGN KEY(release_id,entry_scene_id) REFERENCES scenes(release_id,scene_id)
);
CREATE TABLE catalog (
  case_id varchar(64) NOT NULL, variant_id varchar(64) NOT NULL, active_release_id varchar(64),
  start_enabled boolean NOT NULL DEFAULT FALSE, sort_key integer NOT NULL,
  catalog_rev bigint NOT NULL DEFAULT 0 CHECK(catalog_rev>=0),
  PRIMARY KEY(case_id,variant_id),
  FOREIGN KEY(case_id,variant_id) REFERENCES case_variants(case_id,variant_id),
  FOREIGN KEY(case_id,variant_id,active_release_id) REFERENCES release_approvals(case_id,variant_id,release_id),
  CHECK(NOT start_enabled OR active_release_id IS NOT NULL)
);
CREATE TABLE catalog_history (
  case_id varchar(64) NOT NULL, variant_id varchar(64) NOT NULL, catalog_rev bigint NOT NULL,
  active_release_id varchar(64), start_enabled boolean NOT NULL, sort_key integer NOT NULL,
  operator_id text NOT NULL, request_id varchar(64) NOT NULL, reason text NOT NULL,
  changed_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY(case_id,variant_id,catalog_rev), UNIQUE(case_id,variant_id,request_id),
  FOREIGN KEY(case_id,variant_id) REFERENCES case_variants(case_id,variant_id)
);
-- history는 롤백 보장 기간이 지나도 남는 감사용 문자열이다. 실물 참조는 별도 보호한다.
CREATE TABLE release_holds (
  release_id varchar(64) NOT NULL REFERENCES case_releases(release_id),
  hold_id varchar(64) NOT NULL, reason text NOT NULL,
  PRIMARY KEY(release_id,hold_id)
);

-- 6. 회차는 승인된 판본에 고정. 이벤트와 결과 영수증에 비공개 파일 주소를 남기지 않는다.
CREATE TABLE runs (
  run_id varchar(64) PRIMARY KEY NOT NULL, release_id varchar(64) NOT NULL REFERENCES release_approvals(release_id),
  owner_id text NOT NULL, start_request_id varchar(64) NOT NULL,
  scene_id varchar(64) NOT NULL, save_version integer NOT NULL CHECK(save_version>0),
  state_seq bigint NOT NULL DEFAULT 0 CHECK(state_seq>=0), story_time timestamptz NOT NULL,
  hearts integer NOT NULL CHECK(hearts>=0), outcome_id varchar(64), started_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(run_id,release_id), UNIQUE(owner_id,start_request_id),
  FOREIGN KEY(release_id,scene_id) REFERENCES scenes(release_id,scene_id),
  FOREIGN KEY(release_id,outcome_id) REFERENCES outcomes(release_id,outcome_id)
);
CREATE INDEX runs_by_release ON runs(release_id,run_id);
CREATE TABLE run_missions (
  run_id varchar(64) NOT NULL, release_id varchar(64) NOT NULL,
  mission_id varchar(64) NOT NULL, step_id varchar(64) NOT NULL,
  status text NOT NULL CHECK(status IN ('active','suspended','done')),
  draft_json jsonb NOT NULL, local_flags jsonb NOT NULL, PRIMARY KEY(run_id,mission_id),
  FOREIGN KEY(run_id,release_id) REFERENCES runs(run_id,release_id),
  FOREIGN KEY(release_id,mission_id,step_id) REFERENCES mission_steps(release_id,mission_id,step_id)
);
CREATE TABLE run_sources (
  run_id varchar(64) NOT NULL, release_id varchar(64) NOT NULL, source_id varchar(64) NOT NULL,
  delivered_at timestamptz NOT NULL, read_at timestamptz,
  PRIMARY KEY(run_id,source_id),
  FOREIGN KEY(run_id,release_id) REFERENCES runs(run_id,release_id),
  FOREIGN KEY(release_id,source_id) REFERENCES sources(release_id,source_id),
  CHECK (read_at IS NULL OR read_at>=delivered_at)
);
CREATE TABLE run_social (
  run_id varchar(64) NOT NULL, release_id varchar(64) NOT NULL,
  kind text NOT NULL CHECK(kind IN ('discover','follow','like','open_entry','bookmark_entry','bookmark_source')),
  target_id varchar(64) NOT NULL, occurred_at timestamptz NOT NULL,
  PRIMARY KEY(run_id,kind,target_id), FOREIGN KEY(run_id,release_id) REFERENCES runs(run_id,release_id)
);
CREATE TABLE threads (
  run_id varchar(64) NOT NULL, release_id varchar(64) NOT NULL, thread_id varchar(64) NOT NULL,
  channel text NOT NULL CHECK(channel IN ('comment','dm')), parent_entry_id varchar(64),
  peer_account_id varchar(64), PRIMARY KEY(run_id,thread_id), UNIQUE(run_id,release_id,thread_id),
  FOREIGN KEY(run_id,release_id) REFERENCES runs(run_id,release_id),
  FOREIGN KEY(release_id,parent_entry_id) REFERENCES entries(release_id,entry_id),
  FOREIGN KEY(release_id,peer_account_id) REFERENCES accounts(release_id,account_id),
  CHECK((channel='dm' AND peer_account_id IS NOT NULL AND parent_entry_id IS NULL) OR
        (channel='comment' AND parent_entry_id IS NOT NULL AND peer_account_id IS NULL))
);
CREATE TABLE messages (
  run_id varchar(64) NOT NULL, release_id varchar(64) NOT NULL, message_id varchar(64) NOT NULL,
  thread_id varchar(64) NOT NULL, actor_id varchar(64), account_id varchar(64),
  player_text text, intent text, line_id varchar(64), attachments_json jsonb NOT NULL,
  delivered_at timestamptz NOT NULL, read_at timestamptz, PRIMARY KEY(run_id,message_id),
  FOREIGN KEY(run_id,release_id,thread_id) REFERENCES threads(run_id,release_id,thread_id),
  FOREIGN KEY(release_id,actor_id) REFERENCES actors(release_id,actor_id),
  FOREIGN KEY(release_id,account_id) REFERENCES accounts(release_id,account_id),
  FOREIGN KEY(release_id,line_id) REFERENCES lines(release_id,line_id),
  CHECK((player_text IS NULL) <> (line_id IS NULL)),
  CHECK(read_at IS NULL OR read_at>=delivered_at)
);
CREATE TABLE action_receipts (
  run_id varchar(64) NOT NULL REFERENCES runs(run_id), request_id varchar(64) NOT NULL,
  input_digest text NOT NULL, state_seq bigint NOT NULL, result_json jsonb NOT NULL,
  PRIMARY KEY(run_id,request_id)
);
CREATE TABLE run_events (
  run_id varchar(64) NOT NULL, event_no bigint NOT NULL, request_id varchar(64) NOT NULL,
  event_kind text NOT NULL, payload_json jsonb NOT NULL, PRIMARY KEY(run_id,event_no),
  FOREIGN KEY(run_id,request_id) REFERENCES action_receipts(run_id,request_id)
);
CREATE TABLE once_effects (
  run_id varchar(64) NOT NULL, release_id varchar(64) NOT NULL, mission_id varchar(64) NOT NULL,
  once_key varchar(64) NOT NULL, event_no bigint NOT NULL, PRIMARY KEY(run_id,mission_id,once_key),
  FOREIGN KEY(run_id,release_id) REFERENCES runs(run_id,release_id),
  FOREIGN KEY(release_id,mission_id) REFERENCES missions(release_id,mission_id),
  FOREIGN KEY(run_id,event_no) REFERENCES run_events(run_id,event_no)
);
CREATE TABLE outbox (
  run_id varchar(64) NOT NULL, event_no bigint NOT NULL, job_kind text NOT NULL,
  target_key text NOT NULL, due_at timestamptz NOT NULL, sent_at timestamptz,
  PRIMARY KEY(run_id,event_no,job_kind,target_key),
  FOREIGN KEY(run_id,event_no) REFERENCES run_events(run_id,event_no)
);
CREATE INDEX pending_jobs ON outbox(due_at) WHERE sent_at IS NULL;
CREATE TABLE save_migrations (
  run_id varchar(64) NOT NULL REFERENCES runs(run_id), migration_id varchar(64) NOT NULL,
  before_version integer NOT NULL, after_version integer NOT NULL, backup_ref text NOT NULL,
  applied_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP, PRIMARY KEY(run_id,migration_id)
);
COMMIT;
