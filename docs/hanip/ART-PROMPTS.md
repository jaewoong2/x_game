# 테레비트 그림 제작 기록

## 타이틀과 본방의 박자 신호

기존 게임의 원화를 참고해 내장 이미지 생성 도구로 아래 그림을 만들었다. [타이틀과 본방 비교](godot/first-beat.png)에서 같은 예고와 접촉을 볼 수 있다.

| 그림 | 용도 |
| --- | --- |
| [밤 방송국](../../godot/art/tv/title_studio.png) | TV, 벽, 조리대를 나눠 그린다. 화면이 길어져도 TV와 푸딩의 비율은 유지한다. |
| [요리사 네 자세](../../godot/art/chef_cues.png) | 윗줄은 대기와 준비, 아랫줄은 끄덕임과 차례 넘기기다. [무대](../../godot/game/stage.gd)에서 허리 위치를 고정한다. |
| [토끼 세 자세](../../godot/art/rabbit_cues.png) | 귀를 모으기, 귀를 내리고 쉬기, 귀를 활짝 펴기 순서다. 떼기 직전에는 기존 토끼가 팔을 드는 자세를 쓴다. |
| [보상 두 그림](../../godot/art/rewards.png) | 떡메를 든 토끼는 찹쌀떡 방송의 스티커다. 왕관은 모든 입력이 정확하고 시청률 100%인 판에 붙인다. |

## 제목 로고

[손글씨 원화](../../assets/poses/logo.png)는 [앞선 시안](../../assets/poses/studies/logo_flat.png)의 획과 자리를 참고해 내장 이미지 생성 도구로 그렸다. 앞선 두 시안은 획이 통통해 고무찰흙처럼 보였고, [갈색 선](../../assets/poses/studies/logo_ink.png)은 작은 "채널"을 탁하게 만들어 쓰지 않았다. `python3 scripts/logo_small.py`가 타이틀용 `logo.png`와 방송 선택용 `logo_small.png`를 `godot/art/tv/`에 만든다. 원화를 바꾸면 이 스크립트의 자르는 자리와 [title_logo.gd](../../godot/game/ui/title_logo.gd)의 `PARTS`를 다시 잰다.

```text
Use case: stylized-concept. Actual transparent PNG, landscape 1536x1024. Redraw the hand-lettered Korean title of the reference in THREE separate pieces: TOP CENTER "채널" in coral #e8735a, BOTTOM LEFT "쿵" in deep navy #2b2f4a, BOTTOM RIGHT "짝" in the same navy. At least 40px of empty transparent space between pieces and at the edges. Korean strokes perfectly correct.
Make every piece WIDER AND SQUATTER than the reference: "채널" about 620 wide by 270 high, "쿵" about 660 wide by 540 high, "짝" about 620 wide by 520 high.
FLAT gouache lettering: each stroke is one completely flat opaque color, NO shading, NO gradient, NO highlight, NO bevel, NO texture, NO outline. The charm comes only from the silhouette, as if written with a wide flat sign-painter's brush by hand: strokes have squarish softly rounded ends cut at slightly different angles, clear contrast between thick horizontals and slimmer verticals, small natural wobbles. NOT sausage-shaped, NOT tubular, NOT balloon, NOT clay, NOT a font. Keep the small gaps inside the letters generously open so they stay clear at 100px height.
"쿵" is heavy: very wide, thick, slightly sagging horizontal strokes, sitting low. Its bottom consonant ㅇ is a wide thick navy ring with a large open transparent center, and inside it one chunky short coral #e8735a bar tilted to the right like the pointer of an old TV dial, filling most of the opening without touching the ring.
"짝" is light: a little thinner strokes than "쿵", tilted about 8 degrees with its right side higher, the ends of the strokes flicking upward, as if bouncing up.
No stars, sparkles, motion lines, shadows, glow, background or extra text.
```

## 방송 선택 아이콘

[흰색 아이콘 여섯 개](../../assets/poses/icons.png)는 제목 로고를 참고해 내장 이미지 생성 도구로 그렸다. [게임용 파일](../../godot/art/tv/icons.png)은 원본과 같다. 색은 코드에서 입힌다. 스티커, 소리, 소리 끔, 톱니바퀴는 [air_button.gd](../../godot/game/air_button.gd)가, 별과 왕관은 [goals.gd](../../godot/game/goals.gd)가 쓴다. TV 그림의 글판 테두리는 둘레의 몸통색으로 메워 지웠다.

```text
Use case: stylized-concept. Actual transparent PNG, landscape 1536x1024, invisible grid of THREE equal columns by TWO equal rows, each cell 512x512, exactly SIX isolated icons, each centered in its cell and about 360px wide or tall, at least 60px transparent margin inside every cell.
Every icon is a solid PURE WHITE #ffffff flat silhouette, one single color, painted by hand with the same wide flat sign-painter brush as the lettering in the reference: chunky, slightly uneven edges, softly squarish rounded corners. Any inner detail is a transparent cut-out, never a second color. No outline, no shading, no gradient, no shadow, no texture, no background, no text, no grid lines. NOT a geometric vector icon.
TOP LEFT: a round-cornered square sticker whose bottom right corner is peeling up; the fold is shown by one curved transparent gap.
TOP CENTER: a speaker with two sound waves to its right.
TOP RIGHT: exactly the same speaker, same size and position, with a small x to its right instead of the waves.
BOTTOM LEFT: a settings gear with eight chunky teeth and a round transparent hole.
BOTTOM CENTER: a plump five-pointed star, point up, rounded tips.
BOTTOM RIGHT: a simple three-pointed crown with a flat base, rounded tips.
```

[두 번째 아이콘 여섯 개](../../assets/poses/icons2.png)는 위 아이콘을 참고해 같은 도구로 그렸다. [게임용 파일](../../godot/art/tv/icons2.png)은 원본과 같다. 지금은 공유와 일시정지 그림을 쓴다.

```text
Use case: stylized-concept. Actual transparent PNG, landscape 1536x1024, invisible grid of THREE equal columns by TWO equal rows, each cell 512x512, exactly SIX isolated icons, each centered in its cell and about 360px wide or tall, at least 60px transparent margin inside every cell. Match the reference icon sheet exactly: solid PURE WHITE #ffffff flat silhouettes, painted by hand with a wide flat sign-painter brush, chunky, slightly uneven edges, softly squarish rounded corners, inner details only as transparent cut-outs. No outline, shading, gradient, shadow, texture, background, text or grid lines. NOT geometric vector icons.
TOP LEFT: share symbol, a chunky arrow pointing up out of an open-topped box.
TOP CENTER: pause symbol, two thick upright bars.
TOP RIGHT: play symbol, one plump triangle pointing right.
BOTTOM LEFT: a retro TV set with two short antennas and a transparent cut-out screen.
BOTTOM CENTER: retry symbol, one thick circular arrow, clockwise.
BOTTOM RIGHT: a plump heart.
```

## 찹쌀떡 떡메치기

[분홍 앞치마 토끼](../../assets/poses/rice.png)를 참고해 내장 이미지 생성 도구로 [원화 여섯 자세](../../assets/poses/mochi.png)를 그렸다. [게임용 파일](../../godot/art/poses/mochi.png)은 원본과 같다. 위쪽 행은 대기, 들어 올리기, 내려치기이고 아래쪽 행은 늘리기, 성공, 실수다. 절구 밑면의 중심을 각 칸의 기준점으로 삼았다.

```text
Use case: stylized-concept. Make an actual transparent PNG game sprite sheet 1536x1024 landscape. Exactly SIX animation key drawings in an invisible grid of THREE equal columns by TWO equal rows, matching the layout of the reference. No borders. In EVERY cell draw the SAME WHITE RABBIT in the pink pocket apron from the BOTTOM RIGHT of reference. This adorable small round Korean cartoon rabbit pounds white glutinous rice into tteok with a traditional wooden mallet. All six drawings show the FULL SCENE each time: full rabbit on the LEFT facing right, one honey-colored wooden mallet in its two little round paws, one squat upright cylindrical wood mortar with white rice cake inside on the LOWER RIGHT. No plates. No other characters or scenery. Consistent camera, same proportions. Duplicate EXACTLY the same simple solid thick wooden mortar in ALL 6 CELLS: within each 512x512 cell its center x=347 and y=388, width 236, height 150, base y=463. Smooth warm golden brown, oval rim, solid wood block, one darker strip of shadow, no grain, no ornament. Rabbit's feet on same baseline. Mallet has a slender long straight handle with a large perpendicular cylindrical wooden hammer head at the far END. Keep THE ENTIRE ACTION inside each individual 512x512 cell with at least 24px of TRANSPARENT margin on every side including ears and hammer. Every drawing is completely separate.
Top left: idle smile with mallet resting over shoulder, one glossy ivory mound in mortar. Top center: ready to swing! lifts mallet high above head, eyes determined, rice still round. Top right: WHAM, swings low to the right with eyes squeezed tight, handle now horizontal, flat bottom of the hammer head buried in the center of the rice, squash the white rice out wide over both sides of rim.
Bottom left: sticky pull. Straining rabbit lifting the mallet upwards, a LONG stretchy column of white glutinous rice connects the mound in the mortar to the underside of raised hammer. Bottom center: success! arms lift mallet in celebration, happy wide smile, a single plump white ball of rice popped into the air just above rim with a clear gap to the mallet. Bottom right: oops! rabbit surprised, arms up, glob of sticky white rice clinging to its cheek, mallet dropped lying down across its feet in front of the mortar. No face on the food.
Match the reference's simple beautiful thick hand inked dark chocolate brown contours, warm cream white rabbit, long pink inner ears, rosy oval blush, simple dark expressive eyes, pink apron with front pocket and little bow. Few big clean color shapes, one soft cel shadow per shape, no tiny details, no wood texture. No lettering, no captions, no sparkles, no impact lines, no decorations, no background, no floor, no cast shadows, no halos or outlines around stickers. Transparent alpha.
```

## 제작실 버튼과 손

코드로 그린 버튼과 장갑이 다른 원화 옆에서 튀어, [요리사](../../godot/art/chef.png)와 [푸딩 소품](../../godot/art/props.png)을 참고해 내장 이미지 생성 도구로 [다섯 그림](../../assets/poses/buzzer.png)을 그렸다. [게임용 파일](../../godot/art/poses/buzzer.png)은 원본과 같다. 윗줄은 올라온 버튼, 눌린 버튼, 꾹 누르는 동안 불이 켜진 버튼이고 아랫줄은 내려오는 손과 힘주어 누르는 손이다. 첫 결과에서 두 손의 소매 높이가 달라 한 번 더 맞췄다. 그림을 바꾸면 [studio_cast.gd](../../godot/game/studio_cast.gd)의 `UP`, `DOWN`, `LIT`, `READY`, `PUSH` 좌표를 다시 잰다.

```text
Use case: stylized-concept. Actual transparent PNG game sprite sheet, landscape 1536x1024, invisible grid of THREE equal columns by TWO equal rows, each cell 512x512, exactly FIVE isolated sprites, at least 28px transparent margin inside every cell, nothing touching. Match the reference art exactly: thick-and-thin warm dark chocolate brown hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, a couple of crisp milky glints at upper left. It must look drawn by the same artist as the pudding and the chef. Not vector icons, not clay, not 3D render, no texture, no tiny details.

TOP ROW: one chunky studio buzzer push button, same camera (seen from the front and slightly above), same size, same center and IDENTICAL base in all three cells. Base: a low wide round ivory cream pedestal (#efdfc3) with a dusty navy (#3f4467) collar ring around the cap, width about 430px, bottom of the base at y=440 in the cell. Cap: a big plump glossy rounded coral red dome (#e8735a), like a soft bun, blank with no letters or symbols.
TOP LEFT: at rest. The cap stands tall and proud, about 170px above the collar.
TOP MIDDLE: pushed all the way down. The cap is squashed low and wide into the collar, only about 60px showing, its soft edge bulging slightly over the collar, with a shallow dent at the top center.
TOP RIGHT: exactly the same squashed shape as TOP MIDDLE, but lit up from inside: warm peach-coral glow in the cap, brighter center. Still clearly coral, not yellow. No rays, no halo outside the outline.

BOTTOM ROW: the hand of the show's producer, a right hand coming straight down from above, bare peach skin like the chef's hands, short rounded chubby fingers, ending at a short rolled navy (#3f4467) sleeve cuff cut off cleanly at the top. Same scale and same wrist position in both cells.
BOTTOM LEFT: ready. Index finger pointing straight down, other fingers loosely curled, relaxed wrist. The fingertip is the lowest point, at the horizontal center of the cell, y=470.
BOTTOM MIDDLE: pressing hard. The whole hand leaning its weight down, index finger firmly planted straight down and a bit shortened and squashed at the tip, other fingers clenched tight, knuckles pushed forward. Fingertip at the horizontal center of the cell, y=470.
BOTTOM RIGHT: completely empty and transparent.

No faces, text, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, panels or grid lines.
```

## 예능 컷인과 제작실 도구

Codex가 요리사, 푸딩 소품, 스티커, 제작실 버튼을 참고 이미지로 넣고 내장 이미지 생성 도구로 그렸다. 게임용 파일은 `godot/art/poses/`에 같은 이름으로 있다. `cutins.png`는 해골·영혼·까마귀·번개, `stamp.png`는 자막 도장과 리본, `lever.png`는 컷인 레버, `console.png`는 모니터와 콘솔의 틀이다.

### [cutins.png](../../assets/poses/cutins.png)

```text
Match the reference art exactly: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, a couple of crisp milky glints. It must look drawn by the same artist as the pudding and the chef. Not vector icons, not clay, not 3D, no texture, no tiny details. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. Actual transparent alpha.
The four supplied reference images are style guides only: 1 chef for character linework, 2 pudding for color and highlights, 3 stickers for proportions (omit white borders), 4 buzzer for the navy cuff, hand design and studio prop palette. Design original sprites, distinct from all existing television and game characters. Keep a clean hard alpha edge, zero opacity beyond the brown outline.
Square 1024x1024 transparent PNG game sprite sheet, invisible 2 by 2 grid, four separate cut-in illustrations, one centered per 512x512 square at (256,256), (768,256), (256,768), (768,768). Leave 40 pixels or more clear alpha padding inside each cell. Each silhouette should fit within a 420x420 area.
- TOP LEFT: a chubby round cartoon skull, big head almost a circle like a steamed bun, warm cream #f7ecd8, two large round eye sockets each with a simple dizzy swirl, tiny upside-down heart nose, small wobbly open mouth with three blunt teeth, little crack on the forehead. Funny and dazed, not scary. Front view, no neck, no crossbones, no tears.
- TOP RIGHT: a soul leaving the body: one plump ivory wisp-ghost puff floating up, tail curling to lower left, sleepy blank dot eyes and a tiny open mouth. Opaque, no transparency gradient.
- BOTTOM LEFT: a plump dusty-navy (#3f4467 with #2b2f4a shadow) crow walking to the left in side view, blank half-lidded stare, short golden beak slightly open, thin legs.
- BOTTOM RIGHT: a small grumpy round dusty-navy storm cloud with ONE fat golden yellow (#f3c77b) lightning bolt coming out of its bottom. No face.
```

### [stamp.png](../../assets/poses/stamp.png)

```text
Match the reference art exactly: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, a couple of crisp milky glints. It must look drawn by the same artist as the pudding and the chef. Not vector icons, not clay, not 3D, no texture, no tiny details. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. Actual transparent alpha.
The four supplied reference images are style guides only: 1 chef for character linework, 2 pudding for color and highlights, 3 stickers for proportions (omit white borders), 4 buzzer for the navy cuff, hand design and studio prop palette. Design original sprites, distinct from all existing television and game characters. Keep a clean hard alpha edge, zero opacity beyond the brown outline.
Landscape 1536x1024 transparent PNG game sprite sheet, invisible 3 columns by 2 rows, each cell 512x512. Exactly 5 isolated illustrations. Preserve at least 30px transparent margins inside each region, cuffs fully visible inside canvas with upper edge drawn. Three separate top poses centered at x=256,768,1280. The bottom row has ONE long ribbon occupying the first two thirds of the width and ONE ink pad at x=1280, with a wide transparent gap between them.
A giant wooden-handled rubber stamp for slamming TV captions, held by the producer's right hand: the SAME bare peach hand with short chubby fingers and rolled navy (#3f4467) sleeve cuff as in buzzer.png, coming from the top. Stamp: honey wood knob handle, wide low coral red (#e2674e) rubber block about 300px wide, seen from the front and slightly above. Same stamp size, same horizontal center in all cells.
- TOP LEFT: ready, hand grips the knob from above, stamp level, bottom edge of the rubber block at y=440.
- TOP MIDDLE: slammed down hard, rubber block squashed a little lower and wider, hand clenched and leaning in, bottom edge at y=470.
- TOP RIGHT: pressed and held with effort, same squash as TOP MIDDLE, wrist bent to the right as if dragging the stamp to the right, bottom edge at y=470.
- BOTTOM LEFT + BOTTOM MIDDLE (one sprite spanning both cells, 1024x512): a long horizontal blank paper caption ribbon, cream #fff8ea, slightly wavy hand cut edges, brown ink outline, folded swallow-tail ends, flat empty middle, about 940 x 230, centered.
- BOTTOM RIGHT: a round ink pad tin seen from slightly above, ivory tin, coral red pad.
CRITICAL layout correction: Make the top illustrations SMALLER than usual, with generous clear space around every stamp! Fit the complete hand including navy cuff AND stamp in just the top 44% of the canvas, max 395px tall and 300px wide total per hand-stamp. Stubby short knob, minimal exposed wrist. Ready silhouette bbox (106,45)-(406,440), impact silhouette (605,82)-(931,470), dragging silhouette (1117,82)-(1443,470). Lower row ribbon and pad must both be centered at 75% height. Keep the horizontal band between 46% and 60% of the canvas ENTIRELY EMPTY of any art. Neither row may encroach on the other. No external light.
```

### [scissors.png](../../assets/poses/scissors.png)

편집실의 가위와 필름. Codex가 요리사, 푸딩 소품, 스티커, 버튼, 레버 원화를 참고로 그렸다.

```text
Match the reference art exactly: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, a couple of crisp milky glints. It must look drawn by the same artist as the pudding, the chef and the red buzzer button. Not vector icons, not clay, not 3D, no texture, no tiny details. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. Actual transparent alpha, hard clean edge.
Landscape 1536x1024 transparent PNG game sprite sheet, invisible 3 columns by 2 rows of 512x512 cells. At least 30px clear padding inside every cell, nothing crossing a cell boundary.
TOP ROW: the producer's right hand (the SAME bare peach chubby hand and rolled navy #3f4467 cuff as buzzer.png) coming straight down from above, holding chunky toy-like scissors that point STRAIGHT DOWN. Coral red (#e2674e) finger loops, short fat ivory-silver blades, one navy pivot screw. Same hand, same scale, pivot screw at the SAME spot in all three cells (horizontal center of the cell, y=300). Cuff fully inside the cell.
- TOP LEFT: scissors wide open, blades in a clear big V pointing down.
- TOP MIDDLE: half closed.
- TOP RIGHT: fully closed, blades together as one point straight down, fingers squeezed tight.
BOTTOM ROW: film strip pieces seen flat from the front, no hand. Dusty navy strip, big simple rounded-square sprocket holes along the top and bottom edge (only 4 per edge), one large EMPTY ivory (#f7ecd8) picture window.
- BOTTOM LEFT: one straight intact film frame, about 400 wide x 300 tall, left and right ends cut perfectly straight so copies can sit side by side.
- BOTTOM MIDDLE: the same frame after being snipped off: slightly curled, both ends cut in a simple zigzag.
- BOTTOM RIGHT: a loose crumpled ball of film strip, round and plump, about 300 wide.
```

### [camera.png](../../assets/poses/camera.png)

카메라실의 카메라. 윗줄만 쓴다.

```text
Match the reference art exactly: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, a couple of crisp milky glints. It must look drawn by the same artist as the pudding, the chef and the red buzzer button. Not vector icons, not clay, not 3D, no texture, no tiny details. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. Actual transparent alpha, hard clean edge.
Landscape 1536x1024 transparent PNG game sprite sheet, invisible 3 columns by 2 rows of 512x512 cells. At least 30px clear padding inside every cell, nothing crossing a cell boundary.
TOP ROW: one chunky retro TV studio camera seen from the FRONT and slightly above, same camera angle as the red buzzer. Rounded ivory body (#efdfc3) with dusty navy (#3f4467) trim, a big round navy lens facing the viewer, one plump coral red push button on the TOP CENTER of the body, one small round tally lamp at the upper left of the body front. IDENTICAL body, bottom edge at y=460, centered at x=256, 768, 1280, body about 380 wide. No tripod, no face, no hand.
- TOP LEFT: at rest. Button standing up, lens small and short, lamp dark navy.
- TOP MIDDLE: button pushed all the way down, lens barrel popped out toward the viewer so the lens is MUCH bigger and covers most of the body front, lamp dark.
- TOP RIGHT: same as TOP MIDDLE, tally lamp lit coral red and a warm peach reflection inside the lens glass.
```

### [lever.png](../../assets/poses/lever.png)

```text
Match the reference art exactly: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, a couple of crisp milky glints. It must look drawn by the same artist as the pudding and the chef. Not vector icons, not clay, not 3D, no texture, no tiny details. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. Actual transparent alpha.
The four supplied reference images are style guides only: 1 chef for character linework, 2 pudding for color and highlights, 3 stickers for proportions (omit white borders), 4 buzzer for the navy cuff, hand design and studio prop palette. Design original sprites, distinct from all existing television and game characters. Keep a clean hard alpha edge, zero opacity beyond the brown outline.
Landscape 1536x1024 transparent PNG game sprite sheet, invisible 3 columns by 2 rows of 512x512 cells. Exactly 5 separate sprites. Leave at least 32px clear padding on all sides inside every cell, absolutely nothing crossing any cell boundary. The three bases centered at x=256,768,1280 should be compact enough (about 270px wide) to fit the lever even when horizontal. Keep the handle short so the rightmost red ball is inside the frame. Two hands below at x=256 and 768 ONLY, including whole cuffs within their individual cells. Leave the last cell transparent.
A chunky studio lever on a round ivory pedestal (#efdfc3) with dusty navy collar, like the base in buzzer.png. The lever is a thick short dusty-navy bar with a big coral red ball on the end. IDENTICAL base, base bottom at y=460 and horizontal center in the top three cells.
- TOP LEFT: lever standing straight up, no hand.
- TOP MIDDLE: lever halfway, leaning 45 degrees to the right, no hand.
- TOP RIGHT: lever slammed all the way down to the right, ball low beside the base, base slightly squashed, no hand.
- BOTTOM LEFT: the producer's hand alone (same hand and cuff as buzzer.png) coming from the upper right, gripping an invisible ball: fingers curled around empty space, palm toward the lower left.
- BOTTOM MIDDLE: the same hand open, waving off, fingers spread, coming from the upper right.
- BOTTOM RIGHT: completely empty.
```

### [console.png](../../assets/poses/console.png)

```text
Match the reference art exactly: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, a couple of crisp milky glints. It must look drawn by the same artist as the pudding and the chef. Not vector icons, not clay, not 3D, no texture, no tiny details. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. Actual transparent alpha.
The four supplied reference images are style guides only: 1 chef for character linework, 2 pudding for color and highlights, 3 stickers for proportions (omit white borders), 4 buzzer for the navy cuff, hand design and studio prop palette. Design original sprites, distinct from all existing television and game characters. Keep a clean hard alpha edge, zero opacity beyond the brown outline.
Landscape 1536x1024 transparent PNG game UI sheet, two separate horizontal assets stacked vertically in two 1536x512 rows. Draw only the two requested plain rounded rectangular UI parts, designed to stretch at the centers, no decorative motifs or extra elements. Outer bounds x=68 to 1468 in both rows, y=36 to 476 above, y=548 to 988 below. Preserve a wide gap of transparent pixels at the horizontal midline. Top part is a hollow ring with completely transparent hole, bottom part has solid opaque flat fill. Both have the same straight front-on orthographic view.
- TOP HALF: one retro studio monitor frame, a wide rounded rectangle 1400 x 440, centered at (768, 256), ivory plastic casing (#efdfc3) about 46px thick on every side with hand-inked brown contour inside and outside, evenly thick, straight sides, rounded corners. The SCREEN AREA INSIDE MUST BE FULLY TRANSPARENT. No knobs, legs, antenna or speaker holes.
- BOTTOM HALF: one mixing desk panel seen from the front, a wide rounded rectangle 1400 x 440 centered at (768, 768), ivory rim #fff8ea about 40px thick, flat tan inside #e6d5b8, hand-inked brown contour, straight sides, completely empty: no buttons, sliders or meters.
```

### [keycaps.png](../../assets/poses/keycaps.png)

자막실의 도장을 대신하는 키캡이다. `stamp.png`는 이제 리본만 쓴다.

```text
Match the reference art exactly: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean color shapes, ONE soft cel shadow per shape, one or two crisp milky glints. It must look drawn by the same artist as the pudding and the red buzzer button. Not vector icons, not clay, not 3D, no texture, no tiny details. Absolutely no text, letters, numbers or symbols on the keys. No speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. Actual transparent alpha, hard clean edge.
Landscape 1536x1024 transparent PNG game sprite sheet of chunky toy keyboard keycaps, seen from the front and slightly above, exactly the same camera as the red buzzer. Exactly FIVE isolated sprites, at least 30px clear transparent margin around each.
TOP ROW, three equal 512x512 cells, one square key centered in each, about 360px wide. Every key sits in the same low dusty navy (#3f4467) rounded socket; the socket is IDENTICAL in size and position in all three cells, bottom edge at y=440.
- TOP LEFT: key at rest. A tall chunky ivory cream (#f7ecd8) keycap, wide base and slightly smaller top, big flat EMPTY rounded-square top face, visible front side wall about 90px tall. Top of the cap at about y=95.
- TOP MIDDLE: the same key pushed all the way down into the socket, front wall almost gone (about 20px showing), top face same size, top of the cap at about y=170.
- TOP RIGHT: same pushed-down shape as TOP MIDDLE but the cap is warm golden yellow (#f3c77b).
BOTTOM ROW, two equal 768x512 cells, one LONG space-bar style key centered in each, about 660px wide and the same height and same socket style as the square keys, bottom edge of the socket at y=950.
- BOTTOM LEFT: long key at rest, tall, coral red (#e2674e) cap, big flat EMPTY top face.
- BOTTOM RIGHT: the same long coral key pushed all the way down into its socket.
Use image 1 as a reference for the ink, cel shadows and glints, image 2 for the viewpoint and the contrasting pressed and raised states, image 3 for the softened square corners. Draw only the five blank keyboard keys on their own sockets. All keys face straight forward, no rotation. Each navy socket is a short rounded rectangular plinth. Keep all bases stationary within each row. The three upper sockets share a baseline and have center x=256, 768, 1280. The two lower sockets share a baseline and have center x=384 and 1152. Keep a full band of completely transparent space between the two rows. The top faces stay the same depth when pressed; only the front side wall collapses. No hands or other illustrations. No connecting keyboard body.
```

## 자세별 원화

푸딩과 같은 그림체로 다섯 방송을 이어 보이게 하려고 [요리사](../../godot/art/chef.png) 또는 [푸딩 소품](../../godot/art/props.png)과 [스티커](../../godot/art/stickers.png)를 함께 참고했다. 내장 이미지 생성 도구로 만든 투명 PNG는 [원본 폴더](../../assets/poses/)와 [게임 폴더](../../godot/art/poses/)에 같은 파일로 보관한다. 3열 2행으로 그린 PNG에서 [칸별 영역](../../godot/art/poses/boxes.json)과 [기준점](../../godot/art/poses/feet.json)을 읽어 자세를 바꾼다.

### [직장인](../../assets/poses/office.png)

참고 순서는 `chef.png`, `stickers.png`다.

```text
Use case: stylized-concept. Draw an actual transparent PNG animation sprite sheet for our original mobile rhythm game, landscape 1536×1024, an invisible EXACT 3-column by 2-row grid. Six animation key drawings, all of ONE identical character. Image 1 (the chef) is the STYLE and six-cell layout reference: match that very specific professional hand-inked Korean animation cel style, bouncy tapered dark warm brown brush contours, subtle painterly color modulation and highlights within warm cel shading, vibrant saturated colors, great expressive acting and pleasing chunky silhouettes. Image 2 is the character design reference only. Use no white sticker rim and no drop shadows. NO words, speed lines, symbols, punctuation, text, watermark, labels, backgrounds, panel lines or frames. Real transparent alpha everywhere outside the drawings. Each drawing is fully contained within one 512x512 cell with at least 22 px transparent padding on each side. Each occupies almost the full cell, centered horizontally. Identical scale across all frames. No drawing may touch a neighbor. No simple vector icons. Subject is ONLY the human worker in the TOP MIDDLE of image 2. Faithfully redraw him with the exact messy spiky black bangs, rectangular glasses, peach complexion, red tie, rolled up white shirt sleeves, navy lanyard. Adult Korean office worker, adorable expressive face. Front view, waist up behind a wooden desk, close-up. Every frame MUST include the exact SAME narrow brown wooden desk edge, drawn as one short rounded horizontal bar along the bottom of the cell, stack of white reports on the viewer's LEFT, white coffee mug on viewer's RIGHT, same desk baseline, same width and position. No chair, no legs. He is fighting drowsiness. Emphasize the changing pose, angle and height of his head, shoulders and arms, no copied poses.
TOP LEFT: alert, sitting upright and smiling, open black oval eyes, one hand holding coffee mug on desk.
TOP MIDDLE: heavy drooping eyelids, mouth starting to yawn, one hand propping up cheek, chin drooping a little toward the viewer's left.
TOP RIGHT: a big sleepy nod. Eyes closed, head falling very far forward and down to the left, cheek low on a bent forearm, hair tumbling forward, glasses slipping near nose.
BOTTOM LEFT: sudden startling awake, eyes wide, mouth wide O, sits bolt upright with both open hands popped up beside his face and tie flying sideways. Mug stays on desk.
BOTTOM MIDDLE: wide beaming grin with happy closed curved eyes, relieved pose sitting upright making a small fist pump, eyebrows raised.
BOTTOM RIGHT: collapsed asleep, head resting completely flat ON folded arms ON the desk, eyes closed, mouth slightly open, hair ruffled, papers still at left and mug at right. Do not draw other characters, animals, chef hat, pot or food.
```

### [찹쌀떡](../../assets/poses/rice.png)

참고 순서는 `props.png`, `stickers.png`다.

```text
Use case: stylized-concept. Transparent PNG animation sprite sheet for our own Korean rhythm game. Landscape 1536 x 1024 canvas, SIX isolated game sprites in an invisible THREE columns by TWO rows grid. Each sprite is horizontally centered in its own 512 × 512 cell, clear transparent gutter of at least 28px on ALL sides of each. Six separate drawings, each completely visible, do not touch. Use image 1 for ink and shading style only (ignore its layout and content), image 2 for character style. Match the thick and thin warm dark brown inked contours, saturated luminous cel shading, crisp milky white glints, expressive animated silhouettes, top-left lighting. Adorable hand drawn Japanese and Korean food animation art, no generic geometric icons. No ground, no sticker border or cast shadows, no panels, no divider lines, captions or words. True transparent background.
Subject is ONE beautiful simple, plump, warm ivory white Korean sticky rice cake, pillowy and elastic, a tiny golden cream reflected light along its bottom edge, just a subtle soft pale pink shadow along one side curving under it, big white shine on its upper left like the pudding in image 1. No toppings, NO FACES, markings or outlines inside the rice cake, no fruit, no caramel or sauce. All four versions of it rest on a flat imaginary surface, same camera, viewed just slightly from above. Bare cake alone with nothing under it. Four distinctly different expressions of the same tactile softness.
TOP LEFT: pose one. Relaxed and round, beautiful plump soft little dome with generous thick curved bottom edge. Width 335 height 240.
TOP CENTER: pose two. Same white rice cake stretches UP like a tall mountain with a bouncy peak leaning to the right, still planted. Width 293 height 325.
TOP RIGHT: pose three. Same white rice cake being squashed DOWN, low and wide, a soft wavy bottom silhouette. Width 395 height 155.
BOTTOM LEFT: pose four. Same sticky elastic rice cake being pulled horizontally both directions into a long taffy shape with a smoothly pinched waist, thicker softly rounded ends resting on ground, width 455 height 108. No hands.
BOTTOM CENTER: the EMPTY porcelain dessert plate by itself, a wide, thin horizontal ellipse seen at a shallow angle just like the plate in image 1. White plate with a glossy pink rim, gold trim, decorated by a couple of miniature pink cherry flowers painted on the front lip. No cherry, no leaves, no food or cake on this plate. Width 454 height 135.
BOTTOM RIGHT: draw only the rabbit character from top right of image 2, whole white rabbit in pink apron with tiny pink cheeks, rabbit ears, beaming with excitement and both little empty hands in the air cheering. No cake in hands, no white border. Only one rabbit in the entire sheet.
```

### [펭귄](../../assets/poses/penguin.png)

참고 순서는 `chef.png`, `stickers.png`다.

```text
Use case: stylized-concept. Create a production transparent sprite sheet for our original Korean rhythm game with six hand-drawn animation cels of ONE penguin clapping flippers to music. Landscape 1536 x 1024 px, invisible 3-column by 2-row grid like image 1. Use image 1 (the cook) as a style and layout reference ONLY, and image 2 bottom LEFT as the exact penguin model. Redraw this lovable chubby dark navy-blue penguin with an ivory WHITE heart-shaped face and tummy, little coral blush dabs, warm yellow orange feet and beak, bright cherry RED knotted athletic headband with tails on viewer's left. Keep the wide silhouette, very soft corners and the exact facial design of the character in image 2. Same penguin in all six poses. Match the chef's expressive acting with beautifully hand inked warm chocolate colored contours (organic varied line width), warm cel shading and luminous color, soft brush texture, dimensional folds, saturated colors and a few crisp glints on beak and headband. Full body facing viewer directly, flippers attached, both orange feet visible. No white sticker border, no shadow, no frozen ground or platform. Real transparent alpha all around. No words, lettering, symbols, dividing lines, watermarks, background, props, outer effects or other subjects. Avoid generic vector icon look.
Exactly 6 clearly different poses. Each is fully contained within its own 512 by 512 cell with 22 px of transparent padding on all sides. Consistent torso width about 295px and scale throughout even where flippers are closed, feet anchored same baseline about 460px down within each cell. The poses tell this short energetic action:
TOP LEFT: cheerful ready stance, feet planted, round eyes open, flippers relaxed by sides.
TOP CENTER: winding up, knees bent, both flippers spread wide horizontally, determined expression with little focused brows and open eyes, body squatting.
TOP RIGHT: THE CLAP. Both broad navy flippers come FORWARD to firmly touch tip to tip directly in front of the center of the white belly, like clapping hands. Compress his body slightly, eyes squeezed shut, beak open in an excited laugh.
BOTTOM LEFT: huge triumphant leap up, both flippers thrown high in V salute, feet kicking apart, beaming laugh eyes closed like the reference. Red headband ends streaming.
BOTTOM MIDDLE: landing softly, eyes open, feet splayed, flippers spread diagonally down, head tilted slightly with a delighted expression.
BOTTOM RIGHT: a missed clap, embarrassed, sad, flippers hanging limp, hunched way over head down, one tiny sweat drop on forehead. No tears. No human characters, no other elements.
```

### [김밥 초안](../../assets/poses/roll.png)

참고 순서는 `props.png`, `stickers.png`다.

```text
Use case: stylized-concept. Create an original sprite sheet with SIX ISOLATED GAME PROPS for a lively Korean gimbap chopping rhythm game. True transparent RGBA background. Landscape canvas 1536 by 1024, EXACTLY THREE columns and TWO rows of square 512x512 cells. Place each object fully inside its own invisible cell with at least 24 pixels clear margin all around. Every item is centered in its own cell. Art reference one is the style of ink, glossy highlights and vivid shading (do not draw its contents or use its layout). From art reference two use ONLY the gimbap in bottom middle as a food design reference. Match the illustration of KOREAN GIMBAP exactly: shiny inky deep blue-black seaweed wrapper kissed with a few pale gold toasted sesame seeds, plump individual fluffy shiny white rice grains, delicious distinct blocks of sunny yellow egg, pink ham, emerald greens, and bright orange carrot filling. Rich amber-brown contours with organic variable ink weight, saturated colors, crisp chunky cel shadows, bright bold white shine marks. Professional hand-inked food animation art, delicious and bouncy. NO white sticker border, no outer shadow. NO letters, numbers, text, effects, faces, eyes, decorations, lines between cells or additional objects. Transparent everywhere outside each of 6 props.
TOP LEFT cell 0: A single thick wide light honey maple wooden chopping board, rounded rectangle, gently hand-inked wood grain on the top, seen slightly from above. Width about 460px, height 160px. Completely empty. No hole, no handle.
TOP CENTER cell 1: ONE thick long uncut cylinder of gimbap lying horizontally by itself. Full color round cut end visible facing us on LEFT, glossy cylinder extending toward RIGHT slightly away from us. Show entire roll. Width 438px height 220px. No plate, no knife, no board.
TOP RIGHT cell 2: the exact same whole uncut gimbap roll from 1, same angle and dimensions and baseline, except the middle-left of the shiny seaweed cylinder is being strongly compressed and squashed down from above, a deep sharp indentation in the top silhouette, still one connected piece. Do not show blade.
BOTTOM LEFT cell 3: same cylinder roll as 1 with exactly one thick round slice just cut off at the left end. The left slice tips outward just a little, still leaning on the longer body, touching. Same overall horizontal dimensions and angle as 1. 
BOTTOM CENTER cell 4: just ONE isolated thick round gimbap slice on its edge with delicious colorful cross section facing the viewer and a little of the dark shiny sesame seaweed right side visible. Same orientation as the left end of 1. Enlarge to fill cell.
BOTTOM RIGHT cell 5: a single shiny silver broad chef knife with cheerful glossy bright ruby red handle and little yellow star on handle end. A little cartoon cook's hand holds the handle firmly with a small white chef's cuff at upper right. Wide blade extends towards the LEFT, the cutting edge is nearly horizontal, with the handle toward upper right. No other part of the cook. No food. This is one connected utensil sprite for cooking. Entire knife, hand, cuff must fit inside bottom right cell.
```

### [김밥 중간 시안](../../assets/poses/gimbap-grain.png)

1. 당근채, 계란말이, 우엉 등 실제 속재료를 보이도록 [질감 시안](../../assets/poses/gimbap-study.png)을 그렸다.

```text
Original Korean culinary animation art production sprite atlas. Draw a landscape 1536 x 1024 transparent PNG with exactly SIX ISOLATED game sprites. Grid layout THREE columns and TWO rows, each 512x512 cell with at least 28px empty alpha padding around the sprite. Absolutely no touching or bleeding into other cells. Do not show the grid. All six dishes or props are SEPARATE. No lettering. No ground, no outer shadow or white rim. Not a scene.
ART DIRECTION: beautifully inked, appetizing and highly detailed hand painted food closeup from a traditional 2D animated film set in a Korean neighborhood lunch restaurant. Give each thing an authentic handmade texture with nice dark warm fine outer contour with varied brush width. Airy watercolor pigment, real organic edges, matte surfaces, delicate golden side light. EXCEPTIONALLY delicious, tactile. Avoid 3D, plastic, puffy clay, shiny jelly, toy look, thick black lines or vector simplicity. NO huge artificial white shine. Clean isolated silhouettes. All food is *Korean gimbap*, NOT sushi. Consistent food across the sheet as though cut from a single roll.
Food model for cells 1,3,4: the exact SAME beautiful homemade Korean classic 김밥. The cut face is densely packed: thin feathery individual julienned orange carrot threads at top, folded spinach leaves in moss and emerald on left, little bundle of brown soy braised burdock strands, long sunny turmeric yellow pickled radish, fluffy golden rolled omelette and a slim pink ham strip in the center. Natural irregular slivers tightly nestled together, no geometric square blocks, no gaps. An obvious ring of many individual oblong ivory short-grain rice kernels with tiny warm lavender shadows between grains. Thin, slightly crinkly, roasted almost-black olive tinted seaweed wrapper, subtle wrinkled ink-brush texture along the length, scattered natural small toasted sesame seeds. No faces, no sauce, no fillings falling out.
TOP LEFT cell 0: empty thin rectangular light maple chopping board with softly rounded corners in shallow 3/4 perspective viewed from slightly above, top plane visible, a few subtle knife scratches and organic wood grain, long edge horizontal. Width 450 height 145, no handle, no props on it.
TOP CENTER cell 1: a whole uncut long horizontal cylinder of Korean gimbap. Its colorful round cut end on LEFT is visible, facing the viewer in 3/4. Long seaweed wrapped body recedes toward the RIGHT rising just 12 degrees. Entire roll in frame. Width 450 height 204. No plate or board under it.
TOP RIGHT cell 2: a single elegant sharp Korean kitchen knife with a slim silvery brushed steel blade, a warm reddish-brown wooden handle with two brass rivets. Straight slicing edge. Blade tip LOWER LEFT, handle UPPER RIGHT, diagonally rising at 35 degrees. Show entire knife alone, NO hands or arms.
BOTTOM LEFT cell 3: ONE thin slice of this same gimbap standing on its edge, in the EXACT SAME perspective and orientation as the LEFT END of cell 1, a little seaweed visible along right and top side edge. Same fillings same arrangement. Scale up to take up most of this cell. 
BOTTOM CENTER cell 4: ONE thin slice of this exact same gimbap resting FLAT on the table, cut side facing UP, seen obliquely from above so its face is a horizontal ellipse at about 30 degrees elevation. Black strip of dry seaweed around the narrow side. No plate.
BOTTOM RIGHT cell 5: a loose small scatter of eight ivory cooked rice grains and four tiny golden toasted sesame seeds like crumbs left after slicing. No other items.
```

2. 이 시안과 푸딩 소품을 함께 참고해 선과 색을 조정했다. 게임에서 잔무늬가 너무 두드러져 아래 세 시안을 다시 그렸다.

```text
Use case: style-transfer. EDIT the FIRST image, the existing six-cell Korean gimbap game sprite sheet. Match the gorgeous hand-drawn animation ink and cel colors of the SECOND image (pudding sheet) while retaining the detailed food and natural savory matte seaweed of the FIRST. Strictly keep the first image's positions, scale, general silhouettes, poses, camera angle, 3 column 2 row format, transparent padding and true alpha background. No new objects or changes to layout. Same landscape 1536 x 1024, each 512-square cell contains the exact corresponding sprite from image 1 with transparency on all sides. No sticker rims, letters or shadows. This is a polished animation cel from our Korean cooking game. Give the existing sprites the clear warm cocoa-brown outer ink contours of image 2, about 6px wide at this resolution. Interior ingredient details use thinner articulated lines. Replace watercolor paper grain and realistic texture with warm cel shading and small restrained crisp highlights. Keep the natural, uneven hand-rolled details of the seaweed, toasted sesame and plump individual rice kernels. Preserve the same distinct fillings: fine julienned carrot threads, fresh folded green leaves, burdock strands, fluffy yellow rolled egg, pink ham and sunny yellow pickled radish. Keep all those cuts and strands readable, avoid silly squares or blocks. Do not give seaweed a glossy plastic or rubber look. The wooden chopping board, knife and tiny scattered sesame seeds and rice grains must get the same warm animation treatment. Nothing from the second image should appear in the content. No red sauce. Image 2 is ONLY for stroke quality and shading. No faces or decoration. Preserve every item's angle, width, proportions and 3-column 2-row placement. Crucial: the graphics should be legible at thumbnail size, like a lovingly hand drawn animation of a home-cooked Korean lunch, rich appetizing luminous colors and warm ink.
```

### 김밥 시안 세 장

[푸딩과 시안 A, B, C](godot/gimbap-studies.png)를 게임 화면 너비로 나란히 놓고 비교했다. 푸딩 소품 한 장만 참고해 큰 색면으로 그렸다. 시안 C의 김밥과 시안 B의 둥근 도마를 골랐다.

#### [시안 A](../../assets/poses/studies/A.png)

```text
Design a single Korean gimbap food sprite for the very same mobile rhythm game as the reference pudding. The same artist drew this the same day with the same pen. Match the specific line weight, clean big shapes, gentle cel shadows and very limited palette of that pudding, even simpler than the pudding. Reference is STYLE ONLY. Do NOT draw the pudding, cherry or spoon, and NO atlas. Just ONE centered composition of a small wood cutting board with ONE short plump whole Korean gimbap roll on it and ONE separate slice lying flat in front of that roll. Square 1024 by 1024 transparent PNG, all four edges of the board and every bit of food fully visible in frame, empty transparent margin all sides. No background, no external shadows or white border. Softly weighted warm dark-brown tapered ink contours by hand. Thick outside, thin inside. A clear appealing little drawing readable at 125px. 
The whole short seaweed cylinder lies on the board, about 1.8 times as long as its diameter, extending towards the RIGHT, cut end visible facing left front towards the viewer. The single flat slice is on the same board to the front left, with the same fillings visible from above. Exact same perspective for board, roll and slice. No garnish, no knife, no hands, no lettering, faces or symbols.
Crucial simplification: almost solid deep green-black matte seaweed, ONE understated slim muted teal highlight stroke along the upper curve and ONE simple shadow plane below. NO speckling. Rice is ONE smooth ivory ring with a pale cream shadow and only a few tiny curved dashes implying grains. NO clusters of grains, no beads. Filling: just FIVE large snug irregular patches of color like in a delightful children's animation drawing: golden pickled radish, pale yellow egg, a pair of orange carrot batons, one folded spinach green shape and one piece of pink ham. Nest them at slight angles like real handmade gimbap. No regular grid. No strands. One solid color plus one cel shadow per shape. No hard reflections. No 3-D, NO texture rendering or realism, no wood grain patterns, no ornamental details. Keep the tiny drawing as simple and iconic as the reference. A classic front three-quarter view, bold and graphic. The light honey wooden board has a straight horizontal front edge and softly rounded corners, very shallow side face with two short wood grain marks. The whole roll has a very round generous face and a big gently curved mass of almost flat charcoal blue-green above. NO sesame seeds. Simple and warm, carefully placed, airy. 
```

#### [시안 B](../../assets/poses/studies/B.png)

```text
Design a single Korean gimbap food sprite for the very same mobile rhythm game as the reference pudding. The same artist drew this the same day with the same pen. Match the specific line weight, clean big shapes, gentle cel shadows and very limited palette of that pudding, even simpler than the pudding. Reference is STYLE ONLY. Do NOT draw the pudding, cherry or spoon, and NO atlas. Just ONE centered composition of a small wood cutting board with ONE short plump whole Korean gimbap roll on it and ONE separate slice lying flat in front of that roll. Square 1024 by 1024 transparent PNG, all four edges of the board and every bit of food fully visible in frame, empty transparent margin all sides. No background, no external shadows or white border. Softly weighted warm dark-brown tapered ink contours by hand. Thick outside, thin inside. A clear appealing little drawing readable at 125px. 
The whole short seaweed cylinder lies on the board, about 1.8 times as long as its diameter, extending towards the RIGHT, cut end visible facing left front towards the viewer. The single flat slice is on the same board to the front left, with the same fillings visible from above. Exact same perspective for board, roll and slice. No garnish, no knife, no hands, no lettering, faces or symbols.
Crucial simplification: almost solid deep green-black matte seaweed, ONE understated slim muted teal highlight stroke along the upper curve and ONE simple shadow plane below. NO speckling. Rice is ONE smooth ivory ring with a pale cream shadow and only a few tiny curved dashes implying grains. NO clusters of grains, no beads. Filling: just FIVE large snug irregular patches of color like in a delightful children's animation drawing: golden pickled radish, pale yellow egg, a pair of orange carrot batons, one folded spinach green shape and one piece of pink ham. Nest them at slight angles like real handmade gimbap. No regular grid. No strands. One solid color plus one cel shadow per shape. No hard reflections. No 3-D, NO texture rendering or realism, no wood grain patterns, no ornamental details. Keep the tiny drawing as simple and iconic as the reference. Make this a particularly round soft, chunky cartoon food with the simple curved linework of the pudding. Gently flattened base on the cylinder. Slightly higher viewpoint. A pill-shaped, long oval pale maple board with one slim caramel stripe on the beveled rim like the edge of the pudding plate. No board decoration. A single group of three tiny pale tan sesame seeds near one end of the dark forest green roll. Lean the body diagonally up to the right a little, so the filling is especially large and readable. A small sliver of gap between the two portions.
```

#### [시안 C](../../assets/poses/studies/C.png)

```text
Design a single Korean gimbap food sprite for the very same mobile rhythm game as the reference pudding. The same artist drew this the same day with the same pen. Match the specific line weight, clean big shapes, gentle cel shadows and very limited palette of that pudding, even simpler than the pudding. Reference is STYLE ONLY. Do NOT draw the pudding, cherry or spoon, and NO atlas. Just ONE centered composition of a small wood cutting board with ONE short plump whole Korean gimbap roll on it and ONE separate slice lying flat in front of that roll. Square 1024 by 1024 transparent PNG, all four edges of the board and every bit of food fully visible in frame, empty transparent margin all sides. No background, no external shadows or white border. Softly weighted warm dark-brown tapered ink contours by hand. Thick outside, thin inside. A clear appealing little drawing readable at 125px. 
The whole short seaweed cylinder lies on the board, about 1.8 times as long as its diameter, extending towards the RIGHT, cut end visible facing left front towards the viewer. The single flat slice is on the same board to the front left, with the same fillings visible from above. Exact same perspective for board, roll and slice. No garnish, no knife, no hands, no lettering, faces or symbols.
Crucial simplification: almost solid deep green-black matte seaweed, ONE understated slim muted teal highlight stroke along the upper curve and ONE simple shadow plane below. NO speckling. Rice is ONE smooth ivory ring with a pale cream shadow and only a few tiny curved dashes implying grains. NO clusters of grains, no beads. Filling: just FIVE large snug irregular patches of color like in a delightful children's animation drawing: golden pickled radish, pale yellow egg, a pair of orange carrot batons, one folded spinach green shape and one piece of pink ham. Nest them at slight angles like real handmade gimbap. No regular grid. No strands. One solid color plus one cel shadow per shape. No hard reflections. No 3-D, NO texture rendering or realism, no wood grain patterns, no ornamental details. Keep the tiny drawing as simple and iconic as the reference. An especially economical drawing with relaxed dark espresso ink lines, clean silhouettes and a cozy animation cel palette. Overlapping composition on a long low oblong blond bamboo board with an almost flat horizontal front edge like the reference plate. Low camera, closest to horizontal, nearly side-on but enough to see the left three-quarter view cut face. A dark desaturated jade-black seaweed cylinder, two small sesame marks at most. Give the stuffing a spontaneous off-kilter radial layout, folds in a single green leaf. The loose slice lies flat on its side well in front, slightly overlapping the silhouette of the roll, and feels big enough to pick up. A little warm contact shadow. 
```

### [게임에 적용한 김밥과 칼](../../assets/poses/gimbap.png)

시안 C, 푸딩 소품, 시안 B 순서로 참고했다. 위쪽 세 칸에는 도마·통김밥·칼을, 아래쪽에는 선 조각과 누운 조각 두 가지를 넣었다.

```text
Use case: edit, extracting a sprite atlas from approved original game art. Landscape 1536×1024 PNG, transparent background, EXACT 3 columns by 2 rows grid, six separate isolated clean sprites. No grid lines. Keep everything at least 25px inside its own 512x512 cell. Match the FIRST image's EXACT Korean gimbap proportions, simple characterful shapes, elementary palette, warm thick dark chocolate outlines, simple cel shading. DO NOT ADD DETAIL. Transfer each piece of the approved drawing as-is. NO shadows outside objects, NO white border. Real alpha. ONLY six objects. No text. No face, no sesame, no surface patterns on the roll, no individual rice grains, no extra highlights. One soft charcoal green shadow, one curved muted glint on top. Rice is a single smooth solid cream ring with a few understated dashes. Five bold filling patches of yellow radish, light yellow egg, two orange carrot sticks together, a single folded green leaf, a chunk of pink ham. Cell 1 and 3 must have identical cross-section even at small size.
TOP LEFT: Just ONE EMPTY light honey-colored oval round cutting board like the board from the third image, low viewpoint so it appears a wide thin horizontal ellipse, width 455 height 170. Simple smooth honey surface and a beveled golden edge, NO knife, no food.
TOP MIDDLE: the identical short chunky Korean gimbap log from the FIRST image, alone. Front cut surface faces left front, body continues almost horizontally to right, exact same angle, shape and proportions as first image. Fills most of the width of its square. No ground shadow, no board, no other pieces.
TOP RIGHT: A horizontal kitchen knife from the same set as red star spoon in SECOND image. Exactly HORIZONTAL, broad silver blade with cutting edge on bottom facing down and tip pointing LEFT, red handle on RIGHT with a cute yellow five-pointed STAR on the end just like the spoon in image 2. Sturdy broad blade (height 1/3 of blade length) with a simple soft white highlight. Width 450px. No hand or arms.
BOTTOM LEFT: One slim gimbap SLICE standing vertically on its edge showing the exact same left front face with the very SAME fillings, orientation and angle as the TOP MIDDLE. A short piece of dark seaweed along the right edge about a quarter of the diameter. No shadow beneath it.
BOTTOM MIDDLE: One slice lying FLAT, facing up, the exact foreground slice from the FIRST reference, with the same horizontal ellipse shape, no shadow or board.
BOTTOM RIGHT: A single similar slice also lying FLAT at the same angle as the lower middle one but the filling is rotated a bit and looks slightly different, still five simple ingredients. No shadows. This is a game atlas. Only the six isolated objects on transparent alpha.
```

### [책상과 빙판 등 무대 소품](../../assets/poses/props.png)

푸딩 소품과 방송 스티커를 참고했다.

```text
Use case: stylized-concept. Paint SIX fully isolated game props for a hand-drawn Korean animated rhythm game on a transparent PNG landscape 1536x1024. Invisible exact 3-COLUMN by 2-ROW grid. Each object is neatly centered in its own 512x512 square, with at least 28px transparent padding all around all objects. No touches, no grid lines, no text or labels. Real transparency outside the objects. Use the references as a STYLE GUIDE only. Match the warm dark chocolate rounded brush outlines with variable weight, saturated punchy colors, delicate hand painted cel shading, and carefully placed glints. Expressive dimensional handmade objects in an animated show. No sticker borders. No outer shadow, ground, background, food, characters, faces or letters. No generic flat vector icons.
TOP LEFT: A single wide low wooden FRONT PANEL of an office desk. Horizontal rectangular frontal elevation only, warm cinnamon maple panel with a few subtle wood grain strokes, a slim dark line along the upper edge, two shallow side-by-side inset wood drawers with small rounded brass pulls, flush flat top edge so that a desktop can be placed on top. No legs, no tabletop, nothing above or below. Aspect ratio width 2.6 times height.
TOP MIDDLE: A wide oval floating ice floe for a penguin to stand on. Extremely shallow side view, width 450 pixels height 108. Very pale snow white flat top with frosty cyan angular translucent glints, short irregular sides made of glowing blue ice facets, shiny and a few white dots like ice crystals. Absolutely empty on top, no snow piles.
TOP RIGHT: An adorable nostalgic cherry red small portable retro television, front facing, cyan mint glass screen with some specular glints but blank screen, two silver rabbit-ear antennae on top and brass tuning knobs, little feet.
BOTTOM LEFT: a single cream white report page pinned up with a fat red thumbtack at top center, several horizontal deep-brown short ink lines to suggest a memo, lower right corner slightly curled over, no text. Short portrait proportions.
BOTTOM MIDDLE: a cheerful retro industrial robot claw machine gripper descending from above. Short vertical steel rod enters chunky glossy golden-orange rounded box, two bolts and a mint status light, two very simple short steel pincer fingers opening diagonally downwards. Straight on side view. floating centered upper rod included. Not gripping anything.
BOTTOM RIGHT: an empty factory conveyor belt platform in exact flat front elevation, long horizontal industrial oval-capsule shaped belt loop, steel-blue rubber belt with little rollers and shiny gold bolt centers along the bottom, teal and cream steel accents, thin rail detail. Width 450px, height 95px. Straight level side view so objects can ride on top of it. No legs, no objects on belt.
```

## 무대 배경과 초벌 부품

초벌 부품은 아래의 배경과 함께 만들었다. 배경 네 장은 현재 게임에서 쓴다. 초벌 부품은 제작 과정을 비교할 수 있도록 보관한다.
2026년 12월 31일에 내장 이미지 생성 도구로 네 편의 배경과 캐릭터 부품을 만들었다. 아래는 최종 결과에 쓴 프롬프트 원문이다. [푸딩 주방](../../godot/art/set.png)의 선과 질감을 참고했다. 배경은 불투명 PNG로, 부품은 투명 PNG로 저장했다. 움직이는 부분은 Godot에서 조립한다.

[부품 배치도](../../assets/hand/layout.json)에는 각 칸의 밑그림 위치를, [영역표](../../godot/art/hand/regions.json)에는 완성된 그림에서 읽은 좌표를 기록했다. 아래 밑그림은 현재 스크립트로 만든 투명판이다. 직장인과 펭귄 그림을 만들 때는 같은 배치에 자홍색 바탕을 썼다. [다시 만드는 순서](../WORKFLOW.md)를 참고한다.

## CH. 02 직장인

### [배경](../../assets/sets/set1.png)

```text
Use case: stylized-concept. Original portrait mobile rhythm game environment painting, edge-to-edge, tall 9:16. Single clean background plate for a 2D side-view game. The provided kitchen illustration is a strict STYLE AND LAYOUT reference only. Match its simple rounded forms, warm brown clean ink outlines, subtly grainy hand-painted print texture, cozy diffuse light and limited pastel colors. Do NOT reproduce the camera, jars, cabinets or kitchen. Keep the same horizontal dividing line at exactly 32% height from the top. All identifiable objects and scenery must be contained in the top third. Keep first 9 percent simple for controls. A slim straight horizontal ledge occupies the band from 32 to 37.5 percent down the canvas. The entire lower 62.5% is an EMPTY open play field, a gently shaded material receding in soft perspective with very restrained pattern, no objects or focal points. The game's moving actors and controls will be added later. No text, letters, numbers, icons, borders, characters, animals, faces, food, UI or logos. No corner vignettes or white margins. NEW STAGE: a cozy Korean office on the top floor at sunset. Upper 32% is a wall of huge panoramic office windows showing a layered pastel city skyline in dusty periwinkle purple, little glowing windows and soft peach clouds. Partially lowered indigo horizontal venetian blinds along top edge, a tiny potted plant and two chunky file binders at the far LEFT ONLY; far right a tall leafy office plant. Keep window scenery extra simple and softly faded across the middle, where a moving retro television and paper report will go later. A slim light maple skirting board at 32-37%. The ENTIRE lower 63% below that line is a wide unoccupied lavender office carpet with a very faint large-scale square tile pattern receding in perspective, subtle diagonal sunlight from the windows across the edges. Luminous cosy afternoon palette with pale cool purple dominating the image. NO DESK, no chairs, no TV, no papers, no furniture except side plants. Empty set.
```

### [부품 원본](../../assets/hand/sheet1.png)과 [밑그림](../../assets/hand/guides/sheet1.png)

```text
Use case: style-transfer. Edit the supplied original game sprite atlas into polished hand-painted transparent 2D mobile game sprites. This is a STRICT LAYOUT EDIT. Preserve the same landscape 1536 by 1024 canvas, positions, relative scale, silhouette, angles, colors, simple kawaii proportions and every empty cell. The layout is a grid of THREE columns, TWO rows, each cell 512x512 pixels. Keep each piece centered in its original cell with a transparent margin around it, no touching, no overlap. Replace ALL hot pink background with actual transparent alpha, no pink spill or pink outline, no white background, no grid or text. Each sprite is a separate cutout. Retain warm dark cocoa brown ink outlines with rounded ends, controlled delicate hand drawn ink, softly shaded cel animation colors, a couple of crisp white glints, gentle warm rim light, tiny paper grain and subtle watercolor edge shading INSIDE each object. The finish of a beautifully printed Korean picture book. No sticker halo or external drop shadows. No extra decorations, letters or words. Do not redesign these original characters or compose a scene. Six isolated objects. TOP LEFT blue chair back with a headless white shirt torso and orange tie on it. Keep that torso headless. TOP MIDDLE long thin maple desk edge seen straight on, do not add legs. TOP RIGHT tiny mint hot coffee mug with a wisp of steam. BOTTOM LEFT a smiling office worker's floating head with dark brown hair, square glasses and open dot eyes, no body or neck. BOTTOM MIDDLE the exact duplicate of the same head in the same size, position and orientation within the cell but eyes squeezed shut as in the example. The hair and glasses align perfectly across both frames. BOTTOM RIGHT little copper red retro television with two antennae, mint screen. Exactly 6 parts.
```

## CH. 03 찹쌀떡

### [배경](../../assets/sets/set2.png)

```text
Use case: stylized-concept. Original portrait mobile rhythm game environment painting, edge-to-edge, tall 9:16. Single clean background plate for a 2D side-view game. The provided kitchen illustration is a strict STYLE AND LAYOUT reference only. Match its simple rounded forms, warm brown clean ink outlines, subtly grainy hand-painted print texture, cozy diffuse light and limited pastel colors. Do NOT reproduce the camera, jars, cabinets or kitchen. Keep the same horizontal dividing line at exactly 32% height from the top. All identifiable objects and scenery must be contained in the top third. Keep first 9 percent simple for controls. A slim straight horizontal ledge occupies the band from 32 to 37.5 percent down the canvas. The entire lower 62.5% is an EMPTY open play field, a gently shaded material receding in soft perspective with very restrained pattern, no objects or focal points. The game's moving actors and controls will be added later. No text, letters, numbers, icons, borders, characters, animals, faces, food, UI or logos. No corner vignettes or white margins. NEW STAGE: a magical Korean sunset picnic spot for the rice cake show. Top zone: peach to blush pink evening sky with a few soft apricot ribbon clouds, a luminous round butter-yellow harvest moon near the right third, layered rolling sage and blue-green mountains far away, a small framing branch of pink cherry blossoms at upper left. Flat grassy bank ends at the divider; open unoccupied space across this bank where three tiny rabbits will exercise later. Ledge: front edge of lightly honey-colored wood porch, clean and level. Lower zone: huge bright empty pink woven picnic cloth with an understated low-contrast pink and cream gingham pattern and subtle fabric flecks, a few tiny fallen cherry petals only at outermost edges. Keep over 60% of total image empty cloth. Never add bunnies, rice cakes or a plate. This is a background layer only.
```

### [부품 원본](../../assets/hand/sheet2.png)과 [밑그림](../../assets/hand/guides/sheet2.png)

```text
Use case: style-transfer. Edit the supplied original game sprite atlas into polished hand-painted transparent 2D mobile game sprites. This is a STRICT LAYOUT EDIT. Preserve the same landscape 1536 by 1024 canvas, positions, relative scale, silhouette, angles, colors, simple kawaii proportions and every empty cell. The layout is a grid of THREE columns, TWO rows, each cell 512x512 pixels. Keep each piece centered in its original cell with a transparent margin around it, no touching, no overlap. Keep all areas outside the sprites actual transparent alpha, no glow, no background, no grid or text. Each sprite is a separate cutout. Retain warm dark cocoa brown ink outlines with rounded ends, controlled delicate hand drawn ink, softly shaded cel animation colors, subtle matte highlights and soft lighting, tiny paper grain and subtle watercolor edge shading INSIDE each object. The finish of a beautifully printed Korean picture book. No sticker halo or external drop shadows. No extra decorations, letters or words. Do not redesign these original characters or compose a scene. Only THREE sprites across the top row. ENTIRE BOTTOM HALF must remain fully transparent and empty, as in the provided reference. TOP LEFT a very wide thin horizontal elliptical ivory ceramic dessert plate with a peach and gold rim, completely EMPTY and undecorated. TOP MIDDLE just one vivid green leaf, same tilted angle pointing towards 2 o'clock. TOP RIGHT one cute little smiling cream white bunny with rosy cheeks, long ears and simple raised arms and a strawberry pink round body. No shadow under bunny. Preserve the original proportions and poses exactly. No other objects. Leave ALL bottom cells blank. No food or faces on the objects.
```

## CH. 04 펭귄

### [배경](../../assets/sets/set3.png)

```text
Use case: stylized-concept. Original portrait mobile rhythm game environment painting, edge-to-edge, tall 9:16. Single clean background plate for a 2D side-view game. The provided kitchen illustration is a strict STYLE AND LAYOUT reference only. Match its simple rounded forms, warm brown clean ink outlines, subtly grainy hand-painted print texture, cozy diffuse light and limited pastel colors. Do NOT reproduce the camera, jars, cabinets or kitchen. Keep the same horizontal dividing line at exactly 32% height from the top. All identifiable objects and scenery must be contained in the top third. Keep first 9 percent simple for controls. A slim straight horizontal ledge occupies the band from 32 to 37.5 percent down the canvas. The entire lower 62.5% is an EMPTY open play field, a gently shaded material receding in soft perspective with very restrained pattern, no objects or focal points. The game's moving actors and controls will be added later. No text, letters, numbers, icons, borders, characters, animals, faces, food, UI or logos. No corner vignettes or white margins. NEW STAGE: polar ice rink in the morning. Top 32%: a clear pale turquoise sky with high soft white clouds and a sweeping mint aurora, two distant symmetrical clusters of chunky snow capped blue mountains and rounded blue icebergs at left and right, snow and a remote horizon line, serene and charming. A perfectly horizontal broad empty snowy bank for five small penguins to stand on, those characters will be added in the game. Ledge at 32-37%: translucent turquoise edge of thick shelf ice with a few short cute rounded icicles hanging down at sides only. Lower 63%: huge uninterrupted pastel sky-blue shiny skating ice stretching to the bottom of the frame with sparse subtle cream and white glints and long faint curved skate marks near the left and right edges. No checker pattern here. NO penguins or other animals, NO ice floes or objects in foreground. Dominant color bright powder blue. Cheerful, simple, minimal.
```

### [부품 원본](../../assets/hand/sheet3.png)과 [밑그림](../../assets/hand/guides/sheet3.png)

```text
Use case: style-transfer. Edit the supplied original game sprite atlas into polished hand-painted transparent 2D mobile game sprites. This is a STRICT LAYOUT EDIT. Preserve the same landscape 1536 by 1024 canvas, positions, relative scale, silhouette, angles, colors, simple kawaii proportions and every empty cell. The layout is a grid of THREE columns, TWO rows, each cell 512x512 pixels. Keep each piece centered in its original cell with a transparent margin around it, no touching, no overlap. Replace ALL hot pink background with actual transparent alpha, no pink spill or pink outline, no white background, no grid or text. Each sprite is a separate cutout. Retain warm dark cocoa brown ink outlines with rounded ends, controlled delicate hand drawn ink, softly shaded cel animation colors, a couple of crisp white glints, gentle warm rim light, tiny paper grain and subtle watercolor edge shading INSIDE each object. The finish of a beautifully printed Korean picture book. No sticker halo or external drop shadows. No extra decorations, letters or words. Do not redesign these original characters or compose a scene. TOP LEFT round navy penguin body alone, white belly, yellow beak and scarlet exercise headband with a knot on its right, eyes open. No feet, NO arms, NO wings attached. TOP MIDDLE identical penguin body with eyes closed in glee, otherwise perfectly identical to top left. Both bodies the exact same shape and size, centered the same way. TOP RIGHT the one separate blue flipper as shown, rounded at left, flat shoulder at right. BOTTOM LEFT a wide flat thin oval snow-covered ice floe, straight-on side view. BOTTOM MIDDLE a pair of individual small orange oval penguin feet next to one another, just as shown. BOTTOM RIGHT leave completely empty and transparent. These are animation parts, keep them separate.
```

## CH. 05 김밥

### [배경](../../assets/sets/set4.png)

```text
Use case: stylized-concept. Original portrait mobile rhythm game environment painting, edge-to-edge, tall 9:16. Single clean background plate for a 2D side-view game. The provided kitchen illustration is a strict STYLE AND LAYOUT reference only. Match its simple rounded forms, warm brown clean ink outlines, subtly grainy hand-painted print texture, cozy diffuse light and limited pastel colors. Do NOT reproduce the camera, jars, cabinets or kitchen. Keep the same horizontal dividing line at exactly 32% height from the top. All identifiable objects and scenery must be contained in the top third. Keep first 9 percent simple for controls. A slim straight horizontal ledge occupies the band from 32 to 37.5 percent down the canvas. The entire lower 62.5% is an EMPTY open play field, a gently shaded material receding in soft perspective with very restrained pattern, no objects or focal points. The game's moving actors and controls will be added later. No text, letters, numbers, icons, borders, characters, animals, faces, food, UI or logos. No corner vignettes or white margins. NEW STAGE: a cheerful mint-green automated Korean gimbap lunch factory. Upper 32 percent only: pistachio and light sage tiled factory wall, pastel orange brass pipes with a couple of valve wheels winding around the far LEFT and RIGHT edges, a simple rectangular vent with horizontal slats and one little round analog gauge without numbers. Keep the center of the wall very light and clean, no machine in middle. Keep the lower quarter of this wall entirely empty for a conveyor belt and robot arm that will animate in-game. A straight, thin pale yellow metal sill along the wall bottom with modest dark green rivets. Lower 63% MUST be EMPTY: a pale celadon green worktop with broad square kitchen tiles in soft perspective, gentle warm highlights and soft green shadows like handmade enamel. Low-contrast seams. No conveyor belt, no hands, no cutting tools, no rice, no rolls or counters cluttering the foreground. Dominant color fresh spring green.
```

### [부품 원본](../../assets/hand/sheet4.png)과 [밑그림](../../assets/hand/guides/sheet4.png)

```text
Use case: style-transfer. Edit the supplied original game sprite atlas into polished hand-painted transparent 2D mobile game sprites. This is a STRICT LAYOUT EDIT. Preserve the same landscape 1536 by 1024 canvas, positions, relative scale, silhouette, angles, colors, simple kawaii proportions and every empty cell. The layout is a grid of THREE columns, TWO rows, each cell 512x512 pixels. Keep each piece centered in its original cell with a transparent margin around it, no touching, no overlap. Keep all areas outside the sprites actual transparent alpha, no glow, no background, no grid or text. Each sprite is a separate cutout. Retain warm dark cocoa brown ink outlines with rounded ends, controlled delicate hand drawn ink, softly shaded cel animation colors, subtle matte highlights and soft lighting, tiny paper grain and subtle watercolor edge shading INSIDE each object. The finish of a beautifully printed Korean picture book. No sticker halo or external drop shadows. No extra decorations, letters or words. Do not redesign these original characters or compose a scene. Exactly 6 separate isolated sprites. TOP LEFT a long thin horizontal steel teal conveyor belt casing, NO wheels. TOP MIDDLE perfectly CIRCULAR warm ivory wheel with a vertical slot exactly centered. TOP RIGHT a horizontal rounded rectangular dark deep teal seaweed-wrapped roll body seen from side without any slice or open end. BOTTOM LEFT perfectly CIRCULAR end view of a Korean gimbap roll with warm ivory rice, dark seaweed ring and four colorful rounded rectangular fillings. BOTTOM MIDDLE horizontal kitchen knife blade facing left and coral handle on the right, same exact silhouette. BOTTOM RIGHT orange and gray overhead machine grabber arm. The two circles must be mathematically round, matte, and have fully uniform lighting since they will spin. NO sharp reflective glints or directional shading on the wheel or the gimbap. No faces or anthropomorphic features on any object. No additional objects.
```

## 푸딩 앱 아이콘과 특집 엔딩

참고 원화는 props.png, stickers.png와 특집의 endings.png, chef.png.

One square full-bleed app icon, unrounded corners. Bold simple close-up of one glossy golden caramel pudding topped by a red cherry, with the iconic red spoon with yellow star handle propped diagonally at right, on a small ivory plate, against solid warm teal. No face on food. Strong instantly readable round silhouette, filling 85% of square, crisply outlined as in the reference stickers. No sticker rim. Match the original Korean rhythm game illustrations in the provided reference sheets, bold warm dark brown slightly uneven hand-inked outlines, chunky flat shapes, one gentle cel shadow per area. No text, no logos, no extraneous decorations, no gradients or 3D.

Create a TWO PANEL horizontal 2:1 full bleed game ending illustration sheet, two equally sized SQUARE pictures touching at the exact center, no gutters. LEFT SQUARE: the little black-haired chef in chef hat and the headband penguin from reference together riding a flying gold retro television above a sunset city, holding a golden remote up triumphantly. RIGHT SQUARE: the white rabbit with pink apron as a TV sound engineer in headphones at a desk pressing an enormous red button, a teal control room, small monitors, a delighted chick watching. Characters very large, expressive, dynamic, joyous like the reference ending paintings. Match the original Korean rhythm game illustrations in the provided reference sheets, bold warm dark brown slightly uneven hand-inked outlines, chunky flat shapes, one gentle cel shadow per area. No text, no logos, no extraneous decorations, no gradients or 3D.

## 채널 쿵짝 앱 아이콘 · 2027-01-01

[특집 엔딩](../../godot/art/special.png) 오른쪽의 음향 담당 토끼와 [스티커](../../godot/art/stickers.png)의 토끼를 참고했다. 내장 image_gen으로 두 번 그린 뒤 sips로 배포 크기에 맞췄다. [기존 푸딩](../../assets/icons/pudding.png)은 보관했다.

### [기본 및 iOS](../../godot/art/icon.png) 1024px · [Google Play](../../assets/icons/google-play.png) 512px

Create one finished square full-bleed mobile rhythm game app icon, a fresh close-up redraw based on my game's original art. Image 1 RIGHT panel is the identity and action reference, image 2 top-right bunny is the drawing style reference. Show ONLY that delighted ivory rabbit sound engineer wearing chunky golden yellow headphones, slamming one paw down on a big bright cherry-red arcade buzzer in time with the music. Make this an extremely punchy close-up, not a little full-body character. The round ivory face fills most of the square, tilted diagonally with the ears swept to the upper left and ear tips cropped off the top. Keep the rabbit's two happy closed arc eyes, broad open laughing mouth with coral tongue, no nose, two pink blush ovals. Very clear headphone cup on the left. One big foreshortened ivory mitten paw, pressing the red dome, in the lower center foreground, with two small chunky yellow impact wedges just right of the paw. Red button fills most of the bottom third, bottom base cropped by bottom edge. A hint of pink apron. Keep facial expression and paw contact near center, readable even under circular masking at 40 pixels. Bold saturated deep periwinkle blue flat backdrop, empty from edge to edge. Exactly match the charming hand drawn Korean cartoon style of the references with very thick, confident subtly irregular espresso brown ink, huge flat simple color shapes, one warm peach cel shadow, minimal highlights. Energetic and funny, premium graphic simplicity. No text, no logo, no border, no rounded corners, no white sticker rim, no tiny details, no extra animals, no studio or console, no confetti or notes, no gradients or 3D. One single opaque 1:1 square image.

### [Android 적응형 아이콘 전경](../../godot/art/icon_android.png) 432px

첫 번째 결과를 참고 이미지로 넣었다. 파란 바탕을 포함한 불투명 전경이다. [크기별 비교](godot/app-icon-compare.png)의 원형은 가운데 288px을 잘라 축소했다.

Outpaint this exact image for Android adaptive launcher icon overscan, square canvas. Zoom OUT so the attached original square takes up exactly the middle 64 percent of the new square's width and height, centered. Add equal extra artwork on all four sides. Leave every detail of the original including colors, proportions and linework untouched within that middle square. This should show the FULL rabbit ears, the FULL red button with a simple thin dark navy base, the full pink apron bow, on the exact same flat periwinkle blue. Leave plenty of empty blue breathing space above the ears, on the left and right, below the button. No more characters, no writing, no marks, no scene, no table, no icons, no border or frame. One continuous solid blue background extending to all edges with no seams. Final art will be cropped to a circle of diameter 66.67 percent of the canvas width, centered. Do not draw a circle. Keep the face, yellow headphone, the contact between paw and red button clearly within this central area.

## 오락실 · 2027-01-01

원본은 `assets/arcade/`, 게임에서 쓰는 파일은 `godot/art/arcade/`에 있다. 칸 좌표는 `scripts/arcade_boxes.py`로 잰다.

### burger.png

```text
Create a landscape 1536x1024 transparent RGBA PNG game sprite sheet. Use the six attached references (chef, pudding props, stickers, kitchen, buzzer, keycaps) for drawing style only. Draw twelve separate burger-making sprites. Prioritize extra breathing room. Fit each sprite inside the central THREE QUARTERS of its cell width. Aim for 44 px empty space on the left AND right of each sprite within its cell, so about 88 px empty space between neighbors. Keep even the tallest item (alarm clock) under 245 px tall. Invisible grid of 4 equal columns by 3 equal rows, cells 384x341 px. Center each silhouette at its own cell center, x = 192, 576, 960, 1344 and y = 171, 512, 853. Leave at least 24 px of completely clear padding on all four sides INSIDE each cell. Keep every sprite whole, isolated, uncropped and clear of all borders.

View everything straight from the side and very slightly from above. The burger ingredients must stack perfectly in a game, all WIDE and FLAT, about 300 px across, the same width, horizontal, with only a very shallow sliver of top surface visible. Flatten the layers into slim horizontal bands, especially the middle row, where silhouettes should be five to seven times wider than tall. Keep the generous vertical empty space between rows. No assembled burger, no faces on food.

Top row, left to right
1. Golden bottom bun alone, flat, 300x70 px.
2. A golden round domed top bun alone with five or six big simple sesame seeds, 300x130 px.
3. Thick dark brown grilled beef patty alone, 300x60 px.
4. A single thin yellow square cheese slice about 300 px wide with two soft corners drooping down in front.
Middle row, left to right
1. One bright green lettuce leaf, wavy ruffled edge, 300x60 px.
2. A single red tomato slice in side view, 300x45 px.
3. Pale violet and white onion rings together as one low flat layer, 300x40 px.
4. A fried egg with a flat white and a yellow yolk bump in the middle, 300x70 px.
Bottom row, left to right
1. One rolled sock lying horizontally on its side, broad coral red and ivory stripes, about 280 px wide.
2. A yellow rubber duck toy in profile with a simple dot eye, about 240 px wide.
3. A slightly tilted navy retro alarm clock with two bells, ivory dial with hands and no numbers, about 240 px tall.
4. Exactly TWO distinct skinny wavy bacon rashers, each with its own brown outline and a cream streak, one just above the other, together 300x45 px.

STYLE (match the attached reference art exactly; it must look drawn by the same artist as the pudding and the chef): thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean colour shapes, ONE soft cel shadow per shape on the lower right, a couple of crisp milky white glints at the upper left. Warm Korean variety-show animation cel look. Not vector icons, not clay, not 3D, not photorealistic, no texture noise, no tiny details, no patterns. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. For sprite sheets: actual transparent alpha, zero opacity outside the brown outline, hard clean edge.
```

### squish1.png

```text
Create a landscape 1536x1024 transparent RGBA PNG game sprite sheet. The six attached images (chef, pudding props, stickers, kitchen, buzzer, keycaps) are drawing style references only. Draw six unique soft squishy stress toys as plump, gently rounded blobs, straight-on front view with a softly flattened bottom so each can sit on a table. Use big simple shapes with hand-drawn charm and the warm dimensional cel shading of the pudding and buzzer.

Use an invisible 3-column by 2-row grid, six equal 512x512 px square cells. Place ONE complete isolated sprite at the center of each cell. Centers at x = 256, 768, 1280 and y = 256, 768. Keep all six sprites equally scaled, each about 380–390 px wide and 360–390 px tall INCLUDING all protrusions. Aim for 65 px clear space inside each cell on all sides, minimum 40 px. Leave wide empty gutters of about 130 px between adjacent silhouettes. There should be half as much empty space at the left and right edges of the canvas as between toys. Give the center and right columns plenty of space on their left sides. No cropped edges, no touching, nothing outside these six toys.

Top row, left to right
1. A soft blush-pink peach fading to cream, one small green leaf, no face.
2. A single upright ivory cat paw seen from the pad side with four rounded toes and coral pink jelly pads, no face or arm.
3. A round yellow chick, smooth simple ball shape with a tiny orange beak, two dark dot eyes and coral cheeks. No projecting wings. Keep its entire shape between x=1090 and x=1470.
Bottom row, left to right
1. A single tall and plump white mochi rice cake dome about 365 px tall, soft pink shading, perfectly plain, no face, no topping.
2. A compact chubby coral red octopus, 375 px wide, with a big round head, short stubby rounded legs, two dark dot eyes and a small round mouth.
3. A plump flat-bottomed red strawberry with a few big cream seeds and a green leafy cap, no face.

STYLE (match the attached reference art exactly; it must look drawn by the same artist as the pudding and the chef): thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean colour shapes, ONE soft cel shadow per shape on the lower right, a couple of crisp milky white glints at the upper left. Warm Korean variety-show animation cel look. Not vector icons, not clay, not 3D, not photorealistic, no texture noise, no tiny details, no patterns. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. For sprite sheets: actual transparent alpha, zero opacity outside the brown outline, hard clean edge.
```

### squish2.png

```text
Create a landscape 1536x1024 transparent RGBA PNG game sprite sheet. The six attached images (chef, pudding props, stickers, kitchen, buzzer, keycaps) are drawing style references only. Draw six unique soft squishy stress toys as plump, gently rounded blobs, straight-on front view with a softly flattened bottom so each can sit on a table. Use big simple shapes with hand-drawn charm and the warm dimensional cel shading of the pudding and buzzer.

Leave conspicuously generous transparent padding around every isolated toy. Use an invisible 3-column by 2-row grid, six equal 512x512 px square cells. Place ONE complete isolated sprite at the center of each cell. Centers at x = 256, 768, 1280 and y = 256, 768. Keep all six sprites equally scaled and almost as tall as they are wide. Every sprite fits within the central 70% of its own square cell, about 360 px wide and 360 px tall INCLUDING all protrusions. Make room for extra margin. Allow 76 px clear space inside each cell on all sides, minimum 40 px. Leave wide empty gutters of about 152 px between adjacent silhouettes. There should be half as much empty space at the left and right edges of the canvas as between toys. Give the center and right columns plenty of space on their left sides. No cropped edges, no touching, nothing outside these six toys.

Top row, left to right
1. A thick slice of toast bread standing upright, golden crust with a soft cream inside, plump and rounded, no face.
2. A compact ball-shaped sleeping white seal pup, closed eyes, tiny nose, coral cheeks, tiny flippers resting close against its body.
3. A small compact sky-blue cloud shaped like a ball of cotton, puffy and high with rounded lobes and a flat base, no face. Keep its whole shape between x=1090 and x=1470.
Bottom row, left to right
1. A compact round bright green frog with big eyes on the top of its head and a wide smile.
2. A high-domed ivory steamed dumpling about as tall as wide with a few soft folds gathered into a pleated top, no face.
3. A tall plump golden pudding, warm yellow with a brown caramel top, rounded and soft, no face, no plate, no garnish. Keep its whole shape between x=1090 and x=1470.

STYLE (match the attached reference art exactly; it must look drawn by the same artist as the pudding and the chef): thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean colour shapes, ONE soft cel shadow per shape on the lower right, a couple of crisp milky white glints at the upper left. Warm Korean variety-show animation cel look. Not vector icons, not clay, not 3D, not photorealistic, no texture noise, no tiny details, no patterns. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. For sprite sheets: actual transparent alpha, zero opacity outside the brown outline, hard clean edge.
```


### wax.png

```text
Create one new raster game sprite. Square 1024x1024 PNG with genuine transparent alpha. Use the attached images for style only, especially the pudding's brushwork and the keycap highlights. Do not include any reference objects.
STYLE (match the attached reference art exactly; it must look drawn by the same artist as the pudding and the chef): thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean colour shapes, ONE soft cel shadow per shape on the lower right, a couple of crisp milky white glints at the upper left. Warm Korean variety-show animation cel look. Not vector icons, not clay, not 3D, not photorealistic, no texture noise, no tiny details, no patterns. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. For sprite sheets: actual transparent alpha, zero opacity outside the brown outline, hard clean edge.

ONE big perfectly round ball of smooth hard candy-like wax coating, front view. Place its center precisely at (512,512). The outermost ink silhouette is a 900 px diameter circle with 62 px transparent margins on all four sides. The ball is solid opaque pale ivory white (#fbf3e6) so it can be tinted by code. Give it a confident hand-inked chocolate brown outline with slight line-weight variation, ONE soft cool very pale blue-gray cel shadow crescent hugging the lower right inside the ball, and exactly two crisp milky white glints at the upper left, one longer and one shorter. Within the lower part only, suggest a few soft thick rounded wax drip edges very subtly with a near-ivory tonal change, no dark interior lines. Keep the outside silhouette a perfect circle. Smooth, simple and luminous like a hand-painted animation cel. No cracks, no face, no stand, nothing else.
```

### notes.png

```text
Create a new landscape 1536x1024 transparent PNG sprite sheet for a rhythm game. Use the attached art only for style, especially the hand-inked low coral spacebar key of the keycaps reference. Draw just the tops and shallow front lips of the keys without the navy bases. Five independent sprites total, completely isolated and floating in clear alpha with wide empty gutters. No backdrop.
STYLE (match the attached reference art exactly; it must look drawn by the same artist as the pudding and the chef): thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean colour shapes, ONE soft cel shadow per shape on the lower right, a couple of crisp milky white glints at the upper left. Warm Korean variety-show animation cel look. Not vector icons, not clay, not 3D, not photorealistic, no texture noise, no tiny details, no patterns. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. For sprite sheets: actual transparent alpha, zero opacity outside the brown outline, hard clean edge.

Top row occupies y 0–512. Exactly THREE matching short wide, low horizontal keyboard keycaps, front view from slightly above. Each is a wide bar about 440 px wide by 170 px tall including the lip, with soft rounded corners and a small visible front face in the same hue. Align all at y=256. Left centered at x=256 is ivory cream (#f7ecd8), middle at x=768 is warm golden yellow (#f3c77b), right at x=1280 is dusty pink-coral (#ef9a86). Each has a pair of hand-painted glints near the upper left. Keep a clear gap of 72 pixels between keys.
Bottom row occupies y 512–1024. Exactly TWO separate vertical soft jelly tubes for held notes. Each is a tall rectangular strip about 300 px wide by 420 px tall. One ivory cream (#f7ecd8) at center (384,768), one warm golden yellow (#f3c77b) at center (1152,768). Both have completely straight parallel vertical sides and perfectly horizontal flat cut top and bottom edges, square ends, with one long thin milky vertical glint line just inside the left side and a soft cel shade along the right. No buttons, rims, base or caps on these tubes. Leave the space between the two tubes entirely empty. Keep every outline complete and clear of the canvas edges, especially at the bottom. No lettering, symbols, extra objects, dividing lines or shadows outside the silhouettes.
```

### diner.png

```text
Create one full-bleed opaque portrait background illustration, 1024x1792 or the closest tall portrait size, for a burger stand mobile game. Use the attached art for STYLE ONLY, particularly the mint kitchen background with the checked tabletop. Match its hand-painted animation brushwork, straight-on wall, viewpoint looking slightly down across an immense empty table, simple shapes and restrained background contrast. Draw a different location.
STYLE (match the attached reference art exactly; it must look drawn by the same artist as the pudding and the chef): thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean colour shapes, ONE soft cel shadow per shape on the lower right, a couple of crisp milky white glints at the upper left. Warm Korean variety-show animation cel look. Not vector icons, not clay, not 3D, not photorealistic, no texture noise, no tiny details, no patterns. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. For sprite sheets: actual transparent alpha, zero opacity outside the brown outline, hard clean edge.

Composition is critical. Use the upper 32 percent ONLY for the entire wall scene including the slim wooden counter edge. The remaining lower 68 percent, beginning just above one-third of the canvas height, is a wide unobstructed tabletop extending all the way off the bottom and both sides. Its surface is very soft cream and pale peach-coral gingham checks with subtle perspective widening toward the viewer, just like the kitchen reference, low contrast and light. No table legs or visible floor. The requested checks and wall tiles are the only exceptions to the pattern restriction. Use color changes for the checks, no drawn grid overlay.
At the very top, the wall is a simple field of soft dusty coral square tiles with thin cream grout. One small simple empty wooden shelf at the far left, one small order window opening at the right with a softly warm buttery light behind it, an empty opening in a rounded wood frame. Both are fully inside the frame with breathing room, separated by a broad empty calm center. Below them a clean narrow horizontal honey-wood counter front edge across the width, ending at 32 percent of the image height. Keep it cheerful and spare. No people, no food, no lettering, no signs, no text, no registers or appliances, no camera, no decorations, no objects on the table, no UI. The empty checkered tabletop is the dominant subject.
```

### desk.png

```text
Create one full-bleed opaque portrait 1024x1792 raster background illustration, or the closest tall portrait size. A cozy toy desk at night in a small broadcasting studio. Use the attached images only as style references, especially the mint kitchen background's simple brushwork, tiny shelf and jars, straight-on wall and slightly elevated view across the huge empty foreground table. Translate that gentle hand-painted animation look to a quiet night palette.
STYLE (match the attached reference art exactly; it must look drawn by the same artist as the pudding and the chef): thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean colour shapes, ONE soft cel shadow per shape on the lower right, a couple of crisp milky white glints at the upper left. Warm Korean variety-show animation cel look. Not vector icons, not clay, not 3D, not photorealistic, no texture noise, no tiny details, no patterns. No text, letters, numbers, speed lines, sparkles, floor, cast shadows, sticker rims, halos, glow, panels or grid lines. For sprite sheets: actual transparent alpha, zero opacity outside the brown outline, hard clean edge.

Keep the entire room wall confined to the TOP 32 percent. Place the horizontal rear edge of the desk just ABOVE the upper third of the image, at y=573 on a 1792px tall canvas. The wall is plain dusty navy (#2b2f4a to #3f4467). On the upper left a single small warm wooden shelf holding exactly two plain little lidded jars, no labels. On the upper right a single small round wood-framed window showing a simple soft buttery crescent moon in a quiet blue night sky. Both groupings small and completely visible with generous clearance from all frame edges. Broad blank navy wall between them.
The entire remaining lower 68 percent is one vast, bare, soft felt cutting-mat tabletop, muted lavender blue extending edge to edge and off the bottom of the canvas. It is a single unbroken surface, very low contrast with just a broad, gentle, slightly lighter oval area of diffuse illumination in the middle, feathered into the felt without any visible boundary. No outlined ellipse, no separate mat or rug. Keep the center empty and calm for gameplay. No tiles, no checks, no grid, no markings, no clutter. No people, text, letters, numbers, toys, cameras, microphones, stars, decorations, lamps, furniture legs or other objects.
```

### 왁뿌볼 새 원화 · 2027-01-01

사용자가 첫 볼을 "징그럽다"고 했다. 살색 껍질, 촘촘한 금, 구멍으로 보이는 속살이 피부처럼 보였다. 시안 셋 가운데 A 사탕 껍질 볼을 골랐다. 원본은 `assets/arcade/wax-candy.png`이고 `scripts/arcade_wax.py`가 여기서 테두리, 그림자, 반짝임만 뽑는다. 겉면은 아래의 실물 버전으로 바뀌었다.

#### 왁뿌볼 시안

내장 image_gen에 다음 원화를 순서대로 첨부했다.

1. `godot/art/chef.png`
2. `godot/art/props.png`
3. `godot/art/arcade/squish1.png`

#### 생성 프롬프트

Use case: stylized-concept
Draw one landscape 1536 × 1024 concept sheet for a Korean rhythm arcade game. Six hand-drawn wax candy toys in precisely three aligned columns by two rows. The attached chef (1), pudding props (2), and squishy toys (3) are style references only. Match the same artist's confident warm dark chocolate brown #492828 thick-and-thin ink contours, big clean color shapes, ONE soft cel shadow on the lower right of each form, and a pair of crisp milky white glints on its upper left like the pudding and smooth rice cake. Warm Korean variety show animation cel art. Use the spacing of image 3. Draw only the new objects below, no reference characters or food.
Background: continuous perfectly flat opaque light indigo-purple solid #8f88cc edge to edge. No floor or cast shadows. No panels, lines, labels, text, letters, numerals or watermark. Each invisible 512 × 512 cell contains one centered, completely visible object group with comfortable clear margins. Front view, consistent scale. Make the shapes deliciously smooth and tactile, with a satisfyingly chunky snap.
Top row: three pristine, completely intact glossy shells with absolutely no cracks.
Left: a round pure mint-green hard candy sphere, single color, uninterrupted smooth shiny surface.
Center: a spherical toy vending-machine capsule, upper hemisphere sky blue, lower hemisphere bright lemon yellow, joined by one simple curved equatorial seam. No button.
Right: a plump upright chocolate-egg silhouette with a gently tapered rounded top and wider base, smooth lavender wax with ONE wide mint band wrapping around its belly.
Bottom row: repeat the exact three designs directly below their intact versions, same colors, proportions, seam or band, now each halfway broken open. For each toy show one large continuous opening from its upper right edge where TWO or THREE big curved chunks have just snapped off. Show these detached matching pieces floating a short distance apart next to the remaining shell within its own cell, reading as part of that same object. Give each piece a substantial thick, clean vanilla-cream cross-section edged in brown. The remaining shell has only a couple of bold, simple, widely spaced fracture lines so the whole shell would break into 5–7 large pieces total including detached pieces. One broad unpatterned flat light solid color on the inner wall. Nothing peeking through cracks, no exposed filling, no inner objects. Keep it extremely simple and readable at phone size.
Strict exclusions: no flesh colors, peach, apricot, pink, red, drips, melting, wet streaks, tiny holes, clustered dots, spiderweb cracks, vein-like lines, splinters, crumbs or small debris. No faces, decorations, patterns, speed lines, sparkles, glow, halos, sticker borders, background gradients, noise, 3D, clay, photorealism or mechanical vector icons.

#### 저장 시 색상 보정

생성 후 FFmpeg로 배경을 단색 `#8f88cc`에 맞췄다. 사용한 색상 키는 `colorkey=0x8d85ce:0.04:0.006`이다.

#### 왁뿌볼 A 완성 원화

내장 image_gen에 `concepts.png` 왼쪽 위 512×512 영역과 `godot/art/chef.png`를 순서대로 첨부했다. 두 번 모두 투명 배경을 지정했다.

#### 첫 생성

Use case: precise-object-edit. Final production transparent game sprite. Repaint ONLY the single intact mint candy wax ball from reference 1 at high resolution, correcting its silhouette to a true perfect circle and removing the purple background completely. Reference 2 is the chef artwork for the warm hand-inked animation cel style only. Preserve the mint color, glint shapes and placement and the simple shadow of reference 1 exactly. No other subjects.
Square 1024 × 1024 PNG with true transparent alpha. Precisely center the ball at (512,512), with outer radius 450 pixels including its outline, leaving 62 transparent pixels at every edge. Its outer silhouette must be an extremely regular, smooth, mathematically round circle, identical width and height, so the sprite rolls without wobbling. One continuous rich dark warm chocolate-brown (#492828) hand-inked contour around the whole circle, about 23px thick, subtle natural line weight on the inside. Solid opaque object.
Exactly one even flat luminous mint-green fill like the sample (#94f5b5), one clean gently curving slightly darker mint crescent cel shadow (#79d99c) INSIDE the lower right edge, exactly two crisp pure white glints on the upper left, one long curved rounded brushstroke and a smaller oval just below and to its left as in reference 1. Absolutely uniform smooth flat colors, no grain, mottling, texture, streaks, gradients or extra reflections. Clean antialiased edge. No external shadow, glow, colored fringe, halo, sticker rim, background, floor, checkerboard, extra shapes, drips, holes, cracks, decoration, patterns, seam, face, text or watermark.

#### 최종 원화에 사용한 생성본

Repaint reference 1 as one perfectly round, solid, opaque mint-green candy ball game sprite. The ENTIRE DISK is solid mint candy with a completely solid bright mint-green center. Match the exact colors and drawing of the mint ball in the first reference. Use reference 2 only for the chef artist's warm hand-inked animation cel style. A clean simple sprite, as if from the same Korean rhythm game.
1024 × 1024 PNG. Center the circle exactly on (512,512), radius 450 including the brown outline. The exterior is a precise circle with identical height and width. Maintain equal clear space on all sides. Fully opaque from the center to the edge of the ink, transparency only OUTSIDE the closed outline.
Keep the four colors clean and uniform: one smooth uninterrupted field of bright pastel mint green #94f5b5, a single gently curved darker mint #79d99c crescent of cel shading along the lower right inside edge, two crisp white painted highlights on the upper left (one longer rounded tilted brush stroke and one smaller oval beside it below to the left), and a continuous thick dark chocolate brown #492828 ink outline around the entire circumference. Flat untextured colors, perfectly evenly painted. No holes, no patterns, no streaks, no texture, no cracks, no drips, no face or text, no decoration, no external shadow, halo, glow, floor, white rim or backdrop.

#### PNG 출력

생성본의 중심부가 투명해져서 알파 채널을 보정했다. 생성된 외곽을 기준으로 중심 (512, 512), 반지름 450px에 맞춰 1024×1024로 리샘플링했다. 민트 바탕, 그림자, 흰 반짝임, 갈색 윤곽의 색을 고르게 정리하고 경계에 안티앨리어싱을 적용했다. 볼 안쪽은 불투명하고 바깥은 완전히 투명하다.

### 실물을 보고 다시 그린 왁뿌볼 · 2027-01-01

판매 사진을 생김새와 색 참고로만 썼다. 겉면 무늬 `wax-skins.png`, 비닐 매듭 `wax-knot.png`, 연출 기준 `wax-look.png`가 `assets/arcade/`에 있다.

#### 왁뿌볼 원화 세 장

내장 image_gen을 사용했다. 생성 전에 실물 모음 `../ref/sheet.png`와 `../ref/web/`의 i06, i08, i11, i18, i24, i25, i32 사진을 열어 확인했다. 그림체는 `../art/style.txt`와 hanip-look 기준을 따랐다.

#### look.png

참고 이미지 순서

1. `../wax2/ball.png`
2. `godot/art/chef.png`
3. `../ref/web/i24.jpg`
4. `../ref/web/i32.jpg`
5. `../ref/web/i11.jpg`

Create a polished Korean arcade game animation model sheet, landscape 1536 x 1024. Exactly 3 equal columns x 2 rows on a completely solid opaque light indigo background #8f88cc. NO TEXT of any kind. Six isolated drawings, one per imaginary 512-square cell with clear margins and equal scale.
Use images 1 (mint ball) and 2 (chef) as the exact drawing style: warm dark chocolate brown #492828 thick-and-thin hand-inked outer contours, big clean flat colors, one soft cel shadow lower right, two crisp milky white glints upper left, warm Korean variety show animation cel. Images 3–5 are real wax-covered squishy toys for construction, color placement and deformation only. Draw the toys alone. NO HANDS, fingers, packaging, brand, labels, characters, faces, letters, numbers, icons, grid or panel lines. No table, cast shadow, glow, sticker rim, motion marks, sparkles, texture, 3D or realism.
Each is a soft stretchy colored stress ball covered in a very thin brittle wax layer, sealed inside taut clear thin vinyl. A SMALL tied-off twist of icy pale blue and white clear vinyl at twelve o'clock attached to EVERY ball, a short pinched neck with a little crinkled folded-over flared tab like image 3. No ribbon. The thin wrapper clings closely, no extra outline around the ball.
TOP ROW: pristine unbroken plump perfectly round smooth balls about 365px wide, plus knot. LEFT cotton candy with three large flowing areas, pastel cool candy pink upper left, pale lemon yellow sweeping diagonally through the center, baby sky blue lower right. Clear curved color boundaries. CENTER rich dark chocolate brown shell, no other color visible. RIGHT juicy bright green apple shell, green only.
BOTTOM ROW: directly below each show the SAME toy after several deep thumb presses, thumbs already removed. Give the three toys distinctly different squashed silhouettes. Convey pressure through shape and shading! Flattened and widened, lopsided with soft bulging sides and pronounced inward thumb-shaped concave dents and folds, a dramatic change in silhouette from above. Like images 4 and 5. The brittle wafer-thin coating has cracked into about 14–20 irregular angular polygonal wax plates that ALL REMAIN STUCK ON the same deformed ball under the vinyl. Show substantial bright smooth stretchy colored material between plates in a connected network of varying width. The plates follow the curved slopes down INTO each thumb dent. Keep the broad darkened color of the recessed area and the curved raised lit lip of the fold readable across those plates. No black outlines between plates. The ball is completely sealed, no holes, no peeled-off or flying pieces, no chips or debris. LEFT has pink yellow blue plates over a pale cool creamy interior with one deep off-center dent. CENTER has dark chocolate plates separated by broad fresh mint green channels just like the mint chocolate toy in the photos, two pressed-in valleys. RIGHT has green apple plates over light lime cream and a deep sideways thumb trough and slumped side. Avoid flesh tones, drips, dense hairline cracks, stippling and tiny details. Keep the art graphic, charming and very readable.

#### skins.png

참고 이미지 순서

1. `look.png 생성 원본`
2. `../wax2/ball.png`

Extract only the FLAT SURFACE COLOR maps of the intact top-row toys from the first reference for a 2D game texture atlas. The second reference shows the circular silhouette only. Strict technical texture export. Square 1024x1024 PNG, true transparent background. Four flat circular color swatches in an evenly spaced 2 x 2 grid. Each is an opaque perfect disk radius 240 with 16 px breathing room on all four sides of its 512 x 512 cell. Exactly centered at (256,256), (768,256), (256,768), (768,768). Every disk the same size.
Upper left: faithfully match the top left cotton candy color pattern of reference 1. Three big areas of cool pastel pink upper left, pastel lemon yellow across the middle and pastel sky blue lower right, meeting along clear graceful sweeping S curves diagonally, crisp hard edges, no blending.
Upper right: solid rich dark chocolate brown #663d31 with one large very slightly lighter chocolate color patch #724538 curving organically across the upper left third.
Lower left: solid fresh apple green #9dda43 with ONE large subtly lighter apple green #abe54e patch across the upper left third with a gently flowing boundary.
Lower right: warm cocoa cookie brown #976244 with ONE large subtly lighter cocoa brown #a46e50 color area flowing across the upper left third.
These are raw unlit color maps only. NO outlines whatsoever, absolutely NO highlights or white glints, no border, no shadows, no lighting, no depth, no gradients, no texture noise, no shine, no knots or wrappers, cracks, extra shapes, text, lines, frames or labels. Each color field flat and uniform. Opaque colors edge-to-edge inside the disks; all else zero alpha.

#### knot.png

참고 이미지 순서

1. `look.png 생성 원본`
2. `../ref/web/i24.jpg`
3. `godot/art/chef.png`

Extract and redraw ONLY the tiny white-blue tied vinyl knot sitting on top of the upper middle chocolate ball in reference 1, enlarged as a single isolated game sprite. Reference 2 is the real twist for construction only. Reference 3 is the chef drawing for hand-inked style. No ball at all. 512 x 512 square, real transparent alpha background. Only one small knot of thin clear plastic, fully opaque painted icy pale blue-white so it looks like clear vinyl. Match the little knot in reference 1 exactly: one short pinched wrapped neck at bottom center, the twisted plastic above it fans out to both sides in a single soft asymmetrical crinkled flared shape, a small curve at the top center and two or three tapered blue fold shadows converging into the neck. One crisp milky white glint on the upper left. The short neck ends at the very bottom center of the drawing in a clean shallow curved base where this sprite will attach onto a ball. Wide silhouette, centered horizontally, large in frame, padded so the complete outline is visible. One uninterrupted warm dark chocolate brown #492828 hand-inked outline with thick-and-thin line weight, clean simple color shapes, soft blue-gray cel shadow on lower right. Cute Korean animation cel style. No hands, packaging, ties, string, bow, trailing ends, ball, food, characters, logo, text, shadows outside the object, halo, sticker border, background marks or realism.

#### 출력 보정

- look.png의 배경을 #8f88cc로 통일했다.
- skins.png의 생성 원본에서 각 무늬를 추출해 색면을 고르게 정리했다. 512×512 칸마다 중앙에 반지름 240px인 원으로 맞췄다. 원 바깥은 투명하며 가장자리에만 안티앨리어싱을 적용했다.
- knot.png의 외부 알파 잔여물을 제거하고 안쪽을 불투명하게 했다. 부착부가 아래쪽 중앙에 오도록 512×512에 맞췄다.

### 오락실 목숨 하트

`godot/art/arcade/heart.png`. 참고 이미지는 `godot/art/tv/icons.png`, `godot/art/chef.png`다.

Make a single game sprite strip for the lives indicator in a Korean cartoon arcade game. Adapt the soft plump heart silhouette at the lower right of reference 1 (white UI icons, also shown against purple in reference 3 for visibility). Use the warm chocolate hand-inked contours, simple cel coloring, and rounded shapes of the chef in reference 2. Draw just TWO hearts, the active and inactive versions of the very same icon. Do not include any other reference elements.
Wide 2:1 PNG with real transparent background, target 512 x 256. Exactly two invisible square 256x256 cells side by side. Center one heart at (128,128), one at (384,128). Both hearts have the very same plump silhouette with subtly asymmetric round lobes, one just slightly higher, an obvious dip between lobes, and a softly rounded bottom tip. Match the same outline, same size, same angle, position and baseline in both cells. Each shape is about 220px wide including its outline, leaving at least 16 transparent pixels on every side per cell. Thick, confident, slightly variable hand-drawn dark chocolate brown #492828 outline about 18px wide all around both hearts. Readable even when reduced to only 24px.
Left heart: opaque flat warm coral #e8735a body. ONE smooth darker coral cel shadow tucked inside the lower right edge. Exactly ONE crisp milky white small curved oval glint on the upper left lobe. No other shine.
Right depleted heart: identical brown outline, completely solid opaque flat muted gray-purple #8a7f98 inside it. No highlight, no shading of any kind.
Crisp clean transparent cutout outside the brown ink, fully opaque within. No checkerboard, no white border, no background elements, sticker rims, halos, glow, cast shadows, gradients, textures, patterns, sparks, facial features, characters, writing, numbers, panels, or grid lines.

출력 보정: 512×256 PNG로 축소하면서 생성된 왼쪽 하트의 윤곽을 두 상태에 공통으로 적용했다. 선 굵기를 약 18px로 조정하고 외곽 알파와 색 경계를 안티앨리어싱 처리했다. 선은 `#492828`, 왼쪽 바탕은 `#e8735a`, 그림자는 `#c34d3c`, 반짝임은 `#ffffff`, 오른쪽 바탕은 `#8a7f98`로 정리했다.

## 테레비트 로고 · 2027-01-01

[투명 PNG 원화](../../godot/art/tv/telebeat.png) · [타이틀](godot/telebeat.gif) · [방송 선택](godot/telebeat-home.png)

내장 ImageGen에 `godot/art/chef.png`, `godot/art/props.png`, `godot/art/stickers.png`를 그림체 참고용으로 전달했다. 아래 첫 생성본을 채택했다. 두 번째 간격 조정본은 배경에 무늬가 남아 제외했다. 그림은 수정하지 않고 Godot에서 글자 경계의 기울기에 맞춰 네 조각으로 그린다.

Create a production-ready original hand-illustrated Korean rhythm game title logo on a genuinely transparent background. A single very wide landscape PNG sprite sheet, only ONE horizontal wordmark. The attached game artwork is style reference only, especially the ink outlines, cheerful color palette, hand-painted cel highlights and retro TV at bottom right. Do not depict any of the characters, food, or objects themselves.

The only text reads exactly “테레비트” (Korean Hangul). Design four BIG individually cut out, separately movable, custom hand-lettered syllable blocks, from left to right: 테   레   비   트. First 테 (ㅌ + ㅔ), second 레 (ㄹ + ㅔ), third 비 (ㅂ + ㅣ), fourth 트 (ㅌ above ㅡ). All four belong on ONE row, with equal visual weight. Leave a clear vertical strip of empty alpha between each of the four syllables, including outlines. No overlap and no connecting base. One block per quarter of the canvas. They will each bounce independently on beat. Fill the width of the canvas with the word, don't clip the edges.

Art direction: iconic Japanese 1990s TV variety show title with expressive Korean signwriter strokes, a punchy, cheeky bounce, slightly tilted stances, very fat brush strokes and soft corners, compact silhouettes. Warm deep espresso ink outlines with a slight thicker hand-inked offset underneath, thin warm ivory keyline hugging each individual block, like the supplied game stickers. Paint the entire 테 in vivid tomato coral, 레 in golden egg yolk yellow, 비 in bright mint turquoise, 트 in warm coral red. Restrained little cream-colored brush glints and one shade of cel shadow low on each stroke. A single short pair of V-shaped retro rabbit-ear TV antennas with round knobs grows from the TOP of the turquoise ㅂ of 비 as a signature detail, preserving the legible Korean character. Make it unmistakably custom drawing, not typeset. Clean, high contrast at tiny mobile sizes. No loose decorations, no faces, no extra symbols or punctuation, no English, no subtitles, no frame, no shared border, no background color, no haze, no cast shadows, no mockup.

### 간격 조정 시안 (미사용)

Edit the supplied hand-lettered Korean game logo artwork. Keep exactly the same artwork for 테레비트, colors, highlights, warm ivory sticker rims, dark brown chunky outlines, same golden dual TV antenna sprouting from the third block 비. Make ONE layout change for game sprite use: pull the four separate letter stickers FAR APART so they never touch. This is a horizontal sprite sheet. Preserve the four distinct syllable blocks 테   레   비   트. The lettering is correct in the source. Keep it intact exactly. Shrink each sticker to about 78 percent of its original size, keeping each centered in its own quarter of the canvas, so there is a completely empty, transparent, wide vertical gutter at least a quarter of a letter width between each consecutive pair of syllable stickers. All FOUR stickers must be totally disconnected with NO touching borders or white gaps filled in. Also leave generous transparent margin at every edge of the canvas. One row, large extra wide landscape, equal spacing. Output a clean transparent PNG with smooth precise alpha and no specks. No new marks, no background, no new text, no shadows.

## 2027년 1월 1일 · 백룸 미로 탈출

[복도 콘셉트](../../assets/arcade/backrooms-concept.png)는 무대의 색과 분위기를 잡는 데 썼다. 실제 복도와 조명은 Godot에서 만들고 벽지와 문, 그림자, 손전등은 `godot/art/arcade/`에서 불러온다.

### backrooms-concept.png

Create a single wide cinematic game background illustration, 2.5:1 panoramic banner, edge to edge. Use the attached sprite sheet ONLY as a reference for the bespectacled office worker's design and the original Korean cartoon game's thick deep umber ink and minimal warm cel shading. Draw a new scene, NOT a sprite sheet. An eerie whimsical liminal yellow office labyrinth, endless staggered mustard-yellow partitions with a few faded vertical wallpaper stripes, dark brown skirting, old ochre carpet, low suspended tile ceiling and glowing fluorescent strip lights in strong one point perspective fading into dark olive passage openings. A small glowing green emergency exit pictogram over a door very far away slightly right of center. At the LEFT third x=24% and vertically centered y=51%, the ONE small chibi Korean office worker with dark tousled hair, large rectangular black glasses, ivory white shirt and red necktie from the reference peeks around a yellow wall edge, nervous, wide eyes and one big cartoon sweat drop, fingers gripping the wall. Face occupies about 32% of full image height. His body hidden around the corner. Strong sense of depth, atmospheric pools of yellow light with deep eerie shadows, readable at small size. Dark framing pillars near left and right edges. Charming retro Korean hand drawn cartoon adventure game art. Bold simple shapes. No text, no labels, no logo, no border, no UI, no numbers. No furniture. No desk. No other characters.

### backrooms_wall.png

A finished original hand-painted square 1:1 SEAMLESS TILEABLE TEXTURE for the mustard-yellow wall covering in the supplied game's liminal backrooms corridor. 2D FLAT MATERIAL ONLY, orthographic plane view at exact 90 degrees: fill the entire square edge to edge with just golden yellow, worn old 1970s office WALLPAPER, NOT a scene. Beautiful illustrated background art with painterly, soft gouache and dry brush. A faded geometric Art Deco motif of slender pale butter-yellow and ochre branching vertical herringbone stripes, small repeated stylized abstract chevron ferns in twelve evenly spaced vertical columns across this square. Subtle yet readable from far away. Underlying color bright honey yellow ochre. Age it unevenly with a few small distressed dark pencil scratches, subtle water stain rings, mottled patches, tiny areas of peeling paper, old glue marks, a little grayish water damage concentrated in the lowest 10 percent, that tell of quiet neglect. Creepy yet warm hand illustrated Korean game art. It must tile perfectly horizontally, equal tone on the left and right, flat diffuse albedo, no lighting or directional gradients, no shadows or vignette, NO perspective, NO words, no border, no people, no furniture, no doors, no sockets, no switches, no baseboard, ceiling or floor. One unbroken sheet of illustrated wallpaper.

### backrooms_exit.png

Create a new hand painted game sprite, the eerie EXIT DOOR from the referenced yellow empty office labyrinth, a SINGLE upright dark olive green metal fire door and an illuminated green exit sign directly above it, shown EXACTLY front-facing in elevation, perfectly straight vertical sides, no perspective. It is a door with a thick aged umber doorframe enclosing it, with a rectangular narrow reinforced wire-glass window near the top, light leaking through the glass, shiny ivory and silver horizontal metal push bar across the front. Dramatic thick hand inked umber edges, warm reflected gold light at edges, charmingly distressed cartoon paint chips and scuffs near bottom corners, expressive painterly gouache soft brush texture, atmospheric painted Korean cartoon game art, like the background of a high quality 2D animated feature. Eerie but not bloody. Above it on top edge of doorframe is a single bright emerald green illuminated sign with bold white uppercase text "EXIT" and a tiny white running human pictogram. No other text, no graffiti. Frame, door and attached EXIT sign all fully visible. Entirely isolated standing prop on a fully transparent background, NO floor NO ceiling NO surrounding wall NO room, no people. One asset only. Vertical 1:2 portrait, fill image as much as possible.

### backrooms_shadow.png

Draw ONE small original mildly eerie shadow character for the supplied Korean game. A tall extremely thin, timid, charcoal shadow office worker silhouette, standing still FACING VIEWER FRONT ON, head tilted mildly to the observer's left, sloping narrow shoulders, oversized round head with an unkempt tuft of messy hair, two small glowing warm-ivory round pinpoints for eyes slightly uneven inside thin crooked rectangular glasses, no other facial features. Dark floppy red necktie barely visible in shadow, subtle mustard rim light on the left edge. Very long lanky arms, thin ink-like tapered fingertips, long dark trousers and little black office shoes, slouching rigidly, the figure that might stand watching in the distance at the very end of an empty yellow corridor. Ghostly, a bit spooky yet playful and suitable for a gentle all-ages cartoon. Cute unsettling silhouette, like a shadow of the reference man. Hand painted 2D Korean animated film background style, dry broken edges and brushy dark ink strokes, silhouette mostly near black, very restrained details. No smoke, no props, no blood, no horror violence, no teeth or mouth, no words. Isolated FULL BODY tall narrow sprite centered on strictly transparent background, feet fully visible. No ground shadow, no environment. Portrait 1:2 framing, fill most of image height with the single character.

### backrooms_hand.png

Create an isolated transparent first-person view videogame foreground prop sprite for the illustrated Korean cartoon game in the reference. A single right hand, seen from the viewpoint of the person holding it, gripping a vintage chunky deep petrol-teal flashlight with a black ribbed bezel, small brass rim and a coral red side switch. Show a bit of the white folded business shirt cuff with a single golden button. The hand holds the cylinder pointing AWAY from viewer INTO the distance towards the UPPER LEFT corner. Very important camera angle: seen from BEHIND AND ABOVE the torch from first person, the dark round BACK CAP of the flashlight faces us in the lower right, the wide flared head is in the upper left, its glass lens hidden as it points away from us. NO visible light beam, no glow. The hand and cuff enter the sprite from its bottom right edge while the entire flashlight head fits in frame. Charming chunky cartoon proportions, simple expressive thick chocolate ink lines and warm golden yellow rim light on the fingers, painted cel shading and restrained hand painted brush texture, like the example character art. No head, no face, no body, no background, only hand with torch and bit of white sleeve. Do NOT draw any part of the environment. Crisp clean antialiased silhouette, no outline sticker border, transparent background. Square layout.


## 2027년 1월 1일 · 야구 생중계 (2번 방송 본편 무대)

[타자](../../assets/poses/baseball.png), [투수와 소품](../../assets/poses/baseball_props.png), [배경](../../assets/sets/set1.png)은 Codex의 내장 이미지 생성 도구로 그렸다. 프롬프트와 참고 순서는 [생성 기록](../../assets/poses/studies/baseball/PROMPTS.md)에 있다. 첫 그림은 선이 가늘고 옷 주름과 실밥이 많아 다른 방송과 어울리지 않아 모두 바꿨다. [이전 그림](../../assets/poses/studies/baseball/gemini/)은 보관만 한다.

| 파일 | 칸 |
| --- | --- |
| `baseball.png` | 대기, 다리 들기, 맞는 순간 / 끝까지 휘두름, 기쁨, 헛스윙 |
| `baseball_props.png` | 곰 투수의 대기, 와인드업, 던짐 / 공, 홈플레이트, 빈 전광판 |
| `set1.png` | 잔디 구장. 생성 기록의 `set_b2.png`에서 맨 위 24줄만 고르게 폈다. 긴 화면에서는 맨 윗줄을 늘여 쓰므로 알갱이가 세로줄로 보였다 |

공이 맞는 자리는 [cast.gd](../../godot/game/cast.gd)의 `sweet`이고 세 번째 칸의 방망이 위에 있다. 타자 원화를 바꾸면 함께 맞춘다. 흙 바닥 시안 `set_a2.png`는 푸딩 편과 색이 비슷해 쓰지 않았다.

### 야구 스티커와 특별 엔딩

성공·실패 스티커와 엔딩의 프롬프트는 [PROMPTS.md](../../assets/poses/studies/baseball/PROMPTS.md) 끝에 있다. 성공 스티커는 `stickers.png` 2번 칸, 엔딩은 `endings.png` 2번 칸, 실패 그림은 `baseball_flop.png`에 넣었다.
단체 사진과 업적 사진 다섯 장에서 직장인을 타자로 바꾼 프롬프트도 같은 파일에 있다.

## 업적 사진 36장과 퇴근길 보너스

2027년 1월 1일. [업적 사진](ACHIEVEMENTS.md)용 원화. endings.png, stickers.png, chef.png, props.png를 참고했다. 다음 공통 문장에 시트 규격과 장면 여섯 개를 순서대로 붙였다. 보너스에는 공통 문장 뒤에 단일 장면 지시만 붙였다.

```text
Using supplied game art as reference for exact character designs and style, draw NEW moments for same game's achievement album. Thick dark warm brown hand ink outlines, simple chunky shapes, subtle printed texture, bold warm flat colors single cel shadow, playful expressive poses clear readable at 90px. Food NEVER has faces. No words letters numbers borders captions UI logos or stickers.

Exactly 1536x1024 landscape full bleed contact sheet, 3 equal columns x 2 equal rows, SIX independent square illustrations touch directly with zero gutters. Strict cuts at thirds horizontally and half vertically. Strong color background unique per scene. Keep main subjects centered with generous safe margins within each square. Left to right then second row:
```

### achievements1.png

```text
Smiling chef proudly holding striped movie clapperboard over a pudding in a mint studio; cat rabbit chick audience cheering with glow sticks in red seats under confetti; chef office man rabbit penguin carrying scripts and kimbap in sunny TV hallway; sleepy rabbit and chick at night sharing kimbap beside mixing console; caramel pudding buried under soft colorful toy squishies on break room desk; chef and penguin detectives with magnifying glass following tiny tracks of escaping cherry.
```

### achievements2.png

```text
Sweating rabbit with mallet and office man with baseball bat in intense pose; headband penguin speeding alongside kimbap train in wind; triumphant chef and rabbit raising golden TV remote while crow flees; gold crown on caramel pudding trophy below glowing red studio lamp surrounded by celebrating animals; chaotic empty wrecked set with papers splattered pudding mochi and lone abandoned director baseball cap; dismayed penguin and rabbit stretching but just missing a falling gold star.
```

### achievements3.png

```text
Chef as serious bespectacled director pointing at clipboard; exhausted penguins still smiling clapping under blue spotlights; chef struggling to push prop cart piled with bat mallet rice rolls pudding and skates; penguin and chef high five dropping a red spoon; twelve tiny colorful squishy animal toys crammed together on sofa watching TV; triumphant rabbit with flashlight holding up three cassette tapes just outside dark studio emergency exit.
```

### achievements4.png

```text
Penguin craning neck at towering impossible giant layered hamburger; red headband penguin flying through fluffy clouds with airborne kimbap rolls; chef office worker rabbit penguin and chick wearing gold crowns on red carpet; oblivious happy chef with tiny red cherry perched on top of tall chef hat; squashed soft pudding and mochi toys stuck to wall while laughing rabbit presses them; dizzy penguin with spiral eyes turning dial on yellow retro television with tangled antennas.
```

### achievements5.png

```text
1. The bob-haired chef laughing on the back of a friendly tiny slow green turtle carrying a plate of caramel pudding, sunny mint garden. 2. Red headband penguin plants a red pennant atop three snowy mountain peaks after a hard climb against a pink sunrise. 3. Bespectacled white shirt and red tie office man riding a racing red rocket through an orange speed tunnel at maximum speed, papers flying, exhilarated. 4. Pink apron rabbit proudly holding three gold arcade tokens among colorful purple arcade cabinets, joystick visible. 5. The worried chef looks down at ONE fallen red cherry on the floor next to near-perfect caramel pudding on countertop in a yellow kitchen. 6. Shocked chick stepping on the big wrong red console button by accident setting off the studio confetti cannon over its head, teal studio.
```

[야구 타자](../../godot/art/poses/baseball.png)를 두 번째 참조 이미지로 넣어 최종 원화를 수정했다.

```text
Edit the FIRST image (a full bleed 3x2 square picture grid, 1536 x 1024 landscape). The second image is a character reference only. Replace the bespectacled adult office man in the upper RIGHT picture riding a red rocket. Replace flying office papers with baseballs. In each specified place draw instead the same cute young baseball batter as the reference, with his shiny bright red batting helmet with red ear guard, brown hair, simple cute happy smiling face without glasses, red raglan sleeves and cream buttoned uniform and cream pants, red socks, brown shoes. No tie, no eyewear, no bat. Retain the poses and the emotion, same illustrated style. Keep all other panels, backgrounds, other characters and composition identical. Critical: preserve 3 columns and 2 rows of SQUARE images, divisions at exactly x=512,1024 and y=512. No borders, gutters, lettering, watermarks or labels.
```

### achievements6.png

```text
1. Pink apron rabbit nurse puts an adhesive bandage on a red heart shaped cushion lovingly held by red headband penguin, mint first aid room. 2. Bespectacled office worker with tie exhausted and relieved crossing a red finish tape clutching one last little red heart in his hand, at sunset. 3. The smiling chef learns to tap a red spoon on the beat guided by a row of glowing golden light dots held up by tiny chicks like a runway, indigo kitchen. 4. Red headband penguin with eyes confidently closed clapping its wings to the rhythm on an empty stage under a single amber spotlight, no props. 5. The chef gesturing for silence with index finger to lips next to sleeping chick in television sound booth, blue night. 6. Bespectacled office man and pink apron rabbit relaxing on a low couch in a peaceful softly sunlit TV studio with cup of tea and still curtains, warm pastel peach.
```

[야구 타자](../../godot/art/poses/baseball.png)를 두 번째 참조 이미지로 넣어 최종 원화를 수정했다.

```text
Edit the FIRST image (a full bleed 3x2 square picture grid, 1536 x 1024 landscape). The second image is a character reference only. Replace the bespectacled adult office man in TWO pictures: upper MIDDLE running through red finish tape holding the heart, AND lower RIGHT sitting sipping tea with the rabbit. In each specified place draw instead the same cute young baseball batter as the reference, with his shiny bright red batting helmet with red ear guard, brown hair, simple cute happy smiling face without glasses, red raglan sleeves and cream buttoned uniform and cream pants, red socks, brown shoes. No tie, no eyewear, no bat. Retain the poses and the emotion, same illustrated style. Keep all other panels, backgrounds, other characters and composition identical. Critical: preserve 3 columns and 2 rows of SQUARE images, divisions at exactly x=512,1024 and y=512. No borders, gutters, lettering, watermarks or labels.
```

### achievements_ex.png

```text
Square 1:1 single full bleed special bonus illustration. Cozy candid team photograph outside a rounded TV station after work at dusk, deep periwinkle sky with peach sunset and warm lights, a little distant tower. All four characters laughing close together in foreground with relaxed poses walking home: bob haircut chef with toque, office worker with glasses red tie, rabbit in pink apron, red headband penguin. The little chick sits on the chef hat. Charming hand drawn group snapshot, no text.
```

시트 6개는 각 1536×1024, 단체 스냅은 1254×1254다. 각 칸 가장자리 3px을 제외하고 읽는다. 썸네일에는 밉맵을 쓰고 프레임, 번호, 새 사진 표시, 날짜는 [사진 카드](../../godot/game/ui/photo_card.gd)에서 그린다.

### squish3.png

기존 `squish1.png`와 `squish2.png`를 참고한 [말랑이 13~20번](../../godot/art/arcade/squish3.png)이다. 1774×887 투명 시트를 4열 2행으로 읽는다. 첫 시안의 고래에만 눈과 웃는 입, 볼을 추가했다.

```text
Extend these two supplied squishy toy game sprite sheets with ONE NEW transparent wide 2:1 PNG sprite sheet of eight more toys, same artist. Change layout to exactly FOUR columns by TWO rows, all equal square cells. At x=12.5%,37.5%,62.5%,87.5% and y=25%,75% center ONE complete isolated sprite per cell, each about 75% cell width, similar height, as large as practical with clear transparent gutters and margins. No cropping. No dividers, no lettering, no backdrop or cast shadows. Keep the exact simple soft brown outlines, big rounded shapes with one band of shading along lower right and one or two white jelly glints upper left of the reference. Flat 2D hand drawn, pastel and juicy. Very few details. No sticker stroke, no detached bits. Friendly tiny dark brown eyes and rosy cheeks ONLY on animals. Foods and star absolutely NO faces. Each squishy a fat solid blob, centered, facing viewer, sitting flat, as broad as tall or slightly broader.
Top row left to right: (1) a cute round white bunny head, short pink lined stubby ears, tiny smile. (2) bright orange tangerine fruit with one tiny green leaf touching top, no face. (3) chubby sky blue baby whale front view with little flippers, ivory belly and its tail peeking up to one side; no water. (4) lavender purple five-point star jelly candy with extremely fat rounded points, no face.
Bottom row left to right: (5) sweet round caramel brown bear cub head, small round ears, cream muzzle. (6) thick plump mint macaron with a stripe of cream filling seen from side, no face. (7) small plump navy blue baby penguin sitting, white tummy, small orange beak and feet. (8) a fat round slice of Korean gimbap rice roll, black seaweed outline, ivory rice and three chunky colorful fillings yellow pink green in the middle, no face.
```

## 영화관의 배우와 슬레이트

[영화관 원화](../../godot/art/cinema.png)에 푸딩 편의 chef.png, props.png, stickers.png를 참고했다. 내장 이미지 생성 도구로 투명 배경에 만들었다. 위에서부터 마이크, 크레딧, 슬레이트, 트로피 순서이며 가로로 준비·성공·실패다.

> Create a transparent 3-column by 4-row sprite sheet, 12 isolated drawings. Match the chef reference's loose thick dark brown line art, flat cream colors, and chibi proportions. Brown-haired star, white shirt, red bow tie, midnight tuxedo. Row 1 holds a vintage silver microphone, ready, shouting joyfully, forgetting the line. Row 2 holds a blank ivory scroll, rolled, proudly unrolled, tangled. Row 3 shows only two hands with a classic black-and-cream movie clapperboard, open, snapped shut, broken hinge. Row 4 shows the star with a gold cup, at chest height, triumphantly overhead, fumbling. No text, borders, or background.

## 영화관 명대사 의상

[명대사 배우](../../godot/art/cinema_roles.png)는 기존 테레비트 배우의 둥근 얼굴과 굵은 갈색 외곽선을 유지한 투명 배경 3열 4행 원화다. 이미지 생성 도구에 목도리와 코트, 왕관과 망토, 카드를 든 마술사, 닭다리를 든 요리사 순으로 요청했다. 왼쪽부터 말을 건네는 모습, 힘주어 외치는 모습, 당황하는 모습이다. 배경과 대사는 게임에서 그린다.
