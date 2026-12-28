# DEADFEED 개발 자료 28선

[자료 보드](reference-board.html)를 내려받아 브라우저에서 열면 분야별 검색, 자료 담기, 마크다운 내보내기를 이용할 수 있습니다. 아래 표에서 출처를 바로 열 수도 있습니다.

화면은 검색 미리보기로 검토했습니다. Pinterest 핀 7건 중 V06만 원문도 확인했고 나머지 6건은 검색 이미지로 살폈습니다. 게임은 직접 플레이하지 않았으며 공식 소개와 스토어 설명을 참고했습니다.

외부 저작물의 권리는 각 제작자에게 있습니다. 이미지와 코드는 이 목록에 포함하지 않았습니다. 적용 제안은 향후 검토할 아이디어입니다.

## 첫 실험에 쓸 자료 6개

한 목격자에게 같은 질문을 댓글과 DM으로 보냅니다. 플레이어가 전송 전에 공개 범위를 알아보는지, 같은 관찰에서 나온 두 자료를 별개 증거로 세지 않는지 확인합니다.

[V04 목록에서 대화로](https://www.pinterest.com/pin/dark-chat-ui-design-by-pritesh-sudra--492370171760909735/) · [V06 한 질문과 두 행동](https://www.pinterest.com/pin/682225043536226640/) · [V07 사진과 확인된 사실](https://uk.pinterest.com/pin/3377768467654989/) · [R01 고친 장면까지 자동 재생](https://github.com/inkle/inky) · [R06 직접 입력과 빠른 답장](https://github.com/FaridSafi/react-native-gifted-chat) · [G01 단서 보드와 단계별 힌트](https://apps.apple.com/us/app/an-elmwood-trail/id1627128639)

## UI와 편집 화면 12건

| 번호 · 분야 | 출처와 관찰 | DEADFEED 적용 제안 |
|---|---|---|
| V01 · 피드 | [Dribbble · Tamam A.](https://dribbble.com/shots/15496882-Social-Media-UI-Design-Dark-Mode)<br>사진 위주 피드와 그 위에 겹쳐 열리는 댓글 목록을 비교할 수 있다. | 댓글을 닫으면 원글의 같은 위치로 돌아간다. 조사하던 사진을 잃지 않게 한다. |
| V02 · 피드 | [Pinterest · Savee iOS](https://www.pinterest.com/pin/profile-account-ui-from-savee-ios-app-in-2025--18436679719801645/)<br>계정 정보가 위에 모여 있고 아래 사진은 두 열로 이어진다. | 목격자의 미디어 탭에서 영상을 찾는다. 날짜와 대체 설명으로도 고를 수 있게 한다. |
| V03 · 피드 | [Dribbble · UI Ants](https://dribbble.com/shots/25296293-Comment-Section-Mobile-App-Ui)<br>댓글 목록, 답글, 키보드가 열린 입력 상태를 나란히 볼 수 있다. | 답글 작성 중 원글 한 줄과 수신자를 고정한다. 전송 직전에도 ‘전체 공개’를 남긴다. |
| V04 · 대화 | [Pinterest · Pritesh Sudra](https://www.pinterest.com/pin/dark-chat-ui-design-by-pritesh-sudra--492370171760909735/)<br>대화 목록에는 시각과 최근 한 줄을, 대화 안에는 문장과 사진을 배치했다. | 대화 목록에 최근 답장을 한 줄로 보여 준다. 잠금 알림에는 ‘새 메시지’만 표시한다. |
| V05 · 대화 | [Pinterest · Duskwood 대화](https://www.pinterest.com/pin/jake-duskwood--21462535717648605/)<br>연속 발화의 간격이 짧고 화자가 바뀔 때 말풍선의 정렬이 바뀐다. | 한 답변을 관찰과 부탁으로 나누되 단서는 한 번만 준다. 대사 전체를 즉시 읽는 기능도 둔다. |
| V06 · 대화 | [Pinterest · Episode 선택지](https://www.pinterest.com/pin/682225043536226640/)<br>짧은 질문 아래 같은 너비의 대안 두 개가 놓여 있다. | ‘댓글로 묻기 · 공개’와 ‘DM으로 묻기 · 비공개’를 같은 크기로 제시한다. 정답처럼 강조하지 않는다. |
| V07 · 단서 | [Pinterest · Pin on 추리](https://uk.pinterest.com/pin/3377768467654989/)<br>왼쪽 사진과 오른쪽 근거 목록이 한 쌍을 이룬다. | 휴대폰에서는 원자료를 위에, 확인한 사실과 아직 모르는 점을 아래에 놓는다. |
| V08 · 단서 | [Pinterest · Pin on Edits](https://www.pinterest.com/pin/746330969512776287/)<br>인물 사진, 신상 항목, 사건 요약이 구획으로 나뉜다. | 계정과 발화자를 다른 칸에 쓴다. 공유 계정은 근거를 얻기 전까지 ‘작성자 미확인’으로 둔다. |
| V09 · 단서 | [Pinterest · Detective board](https://www.pinterest.com/pin/295267319337755873/)<br>다수의 사진과 메모를 선으로 연결한 수사 보드다. | 두 자료를 고를 때만 연결을 보인다. 같은 관찰이면 ‘자료 2건 · 관찰 1건’을 표시한다. |
| V10 · 연출 | [Behance · Kenile Achije](https://www.behance.net/gallery/141985647/Notification-Screen)<br>어두운 배경의 잠금 화면과 알림 목록을 단계별로 볼 수 있다. | 사건 안에서만 알림을 띄운다. 시간의 어긋남은 글자로도 표시하고 실제 기기 알림과 구분한다. |
| V11 · 연출 | [itch.io · Last Seen Online](https://jeromegame.itch.io/last-seen-online)<br>짧은 대화 사이에 큰 이미지가 들어가며 읽는 리듬이 달라진다. | 불길한 순간에는 사진 하나와 짧은 반응만 둔다. 흔들림과 강제 대기 없이도 진행되게 한다. |
| V12 · 편집기 | [Dialogue Creator · cwaitt.dev](https://cwaitt.dev/projects/dialogue-creator)<br>대사와 조건을 카드로 구분하고 선택 경로를 선으로 잇는다. | Studio에서 장면을 선택하면 이번 질문에 연결된 조건과 거절 후 복구 경로를 강조한다. |

## GitHub 저장소 10개

| 번호 · 분야 | 출처와 관찰 | DEADFEED 적용 제안 |
|---|---|---|
| R01 · 편집기 | [inkle/inky](https://github.com/inkle/inky)<br>편집 전 선택 경로를 기억해 다시 컴파일한 뒤 그 지점까지 재생한다. | 테스트 회차의 선택 ID를 플레이한 순서대로 재생한다. 삭제한 선택지를 만나면 마지막 정상 장면과 이유를 표시한다.  [map.js](../../apps/studio/studio/map.js) · [play.py](../../apps/api/app/play.py) |
| R02 · 편집기 | [inkle/ink](https://github.com/inkle/ink) · [세부 자료](https://github.com/inkle/ink/blob/master/Documentation/RunningYourInk.md)<br>플레이어에게 보여 주지 않는 부가 정보를 태그로 분리한다. | 선택지 문구를 바꿔도 채널과 의도가 달라지지 않게 한다. 문장 내용으로 동작을 추측하지 않는다.  [model.js](../../apps/studio/studio/model.js) · [content.py](../../apps/api/app/content.py) |
| R03 · 편집기 | [xyflow/xyflow](https://github.com/xyflow/xyflow) · [세부 자료](https://github.com/xyflow/xyflow/blob/main/packages/react/src/additional-components/MiniMap/MiniMap.tsx)<br>노드 기반 편집 UI와 전체 위치를 보여 주는 미니맵 구현을 제공한다. | 기존 지도에 현재 보는 범위와 끊긴 장면 위치를 우선 표시한다. React 전환은 별도 판단한다.  [map.js](../../apps/studio/studio/map.js) · [map.css](../../apps/studio/studio/map.css) |
| R04 · 편집기 | [kieler/elkjs](https://github.com/kieler/elkjs)<br>노드와 연결 위치를 계산하는 그래프 배치 엔진이다. 그리기는 별도다. | 원고의 좌표만 바꾼 사본에서 실험한다. 재시도 선이 본편을 가리는지 비교하고 수동 배치를 보존한다.  [map.js](../../apps/studio/studio/map.js) |
| R05 · 피드 | [bluesky-social/social-app](https://github.com/bluesky-social/social-app) · [세부 자료](https://github.com/bluesky-social/social-app/blob/main/src/view/com/posts/PostFeedItem.tsx)<br>React Native와 TypeScript 앱에서 답글 대상과 스레드 자식 여부를 구분한다. | 답글을 탭하면 부모 글의 맥락을 한 줄로 펼친다. 비공개 증언은 이 목록에 합치지 않는다.  [Player.tsx](../../apps/mobile/src/Player.tsx) |
| R06 · 대화 | [FaridSafi/react-native-gifted-chat](https://github.com/FaridSafi/react-native-gifted-chat)<br>빠른 답장 렌더링과 선택 콜백을 분리해 제공한다. | 분류가 애매할 때 ‘시간 묻기’ 같은 버튼을 제시한다. 버튼과 직접 질문 모두 한 서버 규칙을 사용한다.  [Player.tsx](../../apps/mobile/src/Player.tsx) · [play.py](../../apps/api/app/play.py) |
| R07 · 대화 | [gorhom/react-native-bottom-sheet](https://github.com/gorhom/react-native-bottom-sheet)<br>하단 패널의 멈추는 높이와 키보드 상호작용을 다룬다. | DM 초안을 유지하며 단서 한 장을 첨부한다. 패널을 닫아도 받는 사람과 공개 범위가 유지돼야 한다.  [Player.tsx](../../apps/mobile/src/Player.tsx) |
| R08 · 개발 | [fastapi/full-stack-fastapi-template](https://github.com/fastapi/full-stack-fastapi-template) · [세부 자료](https://github.com/fastapi/full-stack-fastapi-template/blob/master/frontend/package.json)<br>프런트엔드 클라이언트를 API 계약으로 생성하는 스크립트가 있다. | 현재 수기로 선언한 응답 타입부터 자동 생성한다. 토큰 저장과 재시도는 기존 전송 모듈이 맡는다.  [schemas.py](../../apps/api/app/schemas.py) · [transport.ts](../../apps/mobile/src/transport.ts) |
| R09 · 개발 | [pydantic/pydantic-ai](https://github.com/pydantic/pydantic-ai) · [세부 자료](https://pydantic.dev/docs/ai/tools-toolsets/deferred-tools/)<br>실행을 보류하고 승인을 받아 처리하는 도구 호출 흐름을 지원한다. | 현재 Studio의 제안 검토 절차를 유지한다. 모델을 연결할 때에도 승인 직전 원고 수정 번호를 다시 확인한다.  [ai.js](../../apps/studio/studio/ai.js) · [aipanel.js](../../apps/studio/studio/aipanel.js) |
| R10 · 개발 | [mobile-dev-inc/Maestro](https://github.com/mobile-dev-inc/Maestro)<br>YAML로 앱 실행, 누르기, 화면 표시 확인을 순서대로 작성한다. | 첨부 누락 → 자료 추가 → 같은 질문 → 답장 → 재접속까지 기기에서 검증한다. 서버 테스트와 분리한다.  [App.tsx](../../apps/mobile/App.tsx) · [tests](../../apps/api/tests) |

## 게임 사례 6건

| 번호 · 분야 | 출처와 관찰 | DEADFEED 적용 제안 |
|---|---|---|
| G01 · 단서 | [An Elmwood Trail](https://apps.apple.com/us/app/an-elmwood-trail/id1627128639)<br>인물과 증거를 연결하는 보드, 목표별 힌트 세 개를 소개한다. | 기존 두 단계는 유지한다. 첫 힌트는 비교할 위치, 두 번째는 계산 방향만 알려 준다. |
| G02 · 연출 | [Bury Me, My Love](https://apps.apple.com/us/iphone/story/id1457221399)<br>현실 시간에 맞춘 대화 지연과 대기 시간을 없애는 빠른 모드가 있다. | 다른 글 하나를 읽으면 답장이 온다. 바로 확인도 허용하고 단서나 결말에 불이익을 주지 않는다. |
| G03 · 대화 | [I Am Innocent](https://apps.apple.com/us/app/i-am-innocent/id1040968153)<br>답변이 관계에 영향을 주고 선택과 관계에 따라 결말이 달라진다. | 공개 댓글로 민감한 정보를 추궁했다면 DM에서 사과하고 공개 가능한 주제로 다시 질문한다. 사과를 반복해도 보상은 한 번만 준다. |
| G04 · 단서 | [Duskwood](https://apps.apple.com/us/app/duskwood-detective-story/id1479430106)<br>메신저 안에서 사진, 음성메시지, 동영상 등 여러 매체를 이용한다. | 음성에만 답을 숨기지 않는다. 같은 관찰을 자막으로도 제공하며 두 번 세지 않는다. |
| G05 · 피드 | [A Normal Lost Phone](https://accidentalqueens.com/press/a_normal_lost_phone/)<br>문자, 사진첩, 앱에 흩어진 기록을 탐색한다. | 프로필 미디어와 과거 답글에서 같은 영상을 찾을 수 있게 한다. 두 경로로 열어도 자료는 하나다. |
| G06 · 연출 | [Sara Is Missing](https://apps.apple.com/us/app/sara-is-missing/id1181038779)<br>여러 상대와 대화하고 전화와 숨은 곁이야기를 접할 수 있다. | 선택 조사 알림은 읽지 않아도 된다. 나중에 돌아왔을 때 질문 초안과 첨부가 남아야 한다. |
