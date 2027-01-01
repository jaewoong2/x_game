# 교체하기 전 야구 원화 프롬프트

## 2027년 1월 1일 · 야구 생중계 (2번 방송 본편 무대)

기존 2번 방송(`직장인 졸음 참기`)의 114 BPM 박자표를 유지하면서 본편 무대를 야구 생중계 컨셉으로 교체했다. `chef.png`, `penguin.png`, `props.png`, `set3.png`를 그림체·구도 참고 이미지로 넣고 생성한 뒤 투명 알파 정리와 1536×1024(3×2) / 941×1672 규격 맞춤을 거쳤다.

### [야구 타자](../../../../../assets/poses/baseball.png)

참고 순서는 `chef.png`, `penguin.png`다. 윗줄은 대기·와인드업(다리 들기)·임팩트 스윙, 아랫줄은 홈런 팔로우스루·승리 세리머니·헛스윙이다.

```text
Use case: stylized-concept. Draw an actual transparent PNG animation sprite sheet for our original Korean mobile rhythm game, landscape 1536x1024, an invisible EXACT 3-column by 2-row grid of 512x512 cells. Six animation key drawings of ONE identical character: an adorable energetic cartoon Korean baseball batter kid (short messy dark brown hair peeking out from under a retro navy-blue baseball cap with a coral-red brim, warm peach skin, rosy oval cheeks, crisp cream-ivory baseball uniform shirt and pants with simple coral-red sleeves and navy stirrup socks, brown cleats, holding a chunky honey-brown wooden baseball bat).
Match image 1 (the chef) art style EXACTLY: thick-and-thin bouncy dark chocolate brown (#492828) hand-inked brush contours, big clean flat color shapes, ONE soft cel shadow per shape, a couple crisp highlights, expressive faces and big clear silhouettes. NOT vector icons, NOT 3D, NOT clay, NO fabric texture, NO tiny stripes or noisy details, NO numbers or letters on the uniform or cap.
NO words, NO speed lines, NO impact sparks, NO baseballs, NO symbols, NO text, NO backgrounds, NO floor, NO cast shadows, NO white sticker rims, NO grid lines or borders. True transparent alpha everywhere outside the drawings.
Each drawing is completely isolated inside its own 512x512 cell with at least 26px transparent padding on every side including bat and cap. Consistent character scale across all 6 cells, full body standing with both cleats anchored at the SAME bottom baseline around y=462 inside each 512x512 cell. The batter stands slightly to the left of center facing three-quarter right so the bat swings toward the right/front strike zone.
TOP LEFT (idle): Cheerful ready batter stance, knees slightly bent, both feet planted, confident smiling face looking right-front, holding the wooden bat upright resting comfortably over the back (left) shoulder.
TOP CENTER (wind-up ready): Stepping front foot slightly up in a lively leg-kick, torso coiled back, holding the wooden bat cocked high and back behind the shoulder, focused determined eyes locked forward to the right.
TOP RIGHT (swing contact): Mid-swing power contact! Front foot planted firmly, hips rotating, arms extended forward swinging the wooden bat horizontally straight out across the front-right strike zone, intense determined expression with eyes narrowed and mouth clenched. NO baseball drawn.
BOTTOM LEFT (home run follow-through): Explosive triumphant follow-through! Body spun joyfully after smashing a home run, wooden bat wrapped high around the far shoulder, mouth wide open in an ecstatic cheer, sparkling happy eyes, cap firmly on head.
BOTTOM CENTER (celebration): Standing upright beaming with happy curved closed-eye grin, raising the wooden bat high up with one hand in a victory salute and other fist pumped happily.
BOTTOM RIGHT (missed swing whiff): Comical off-balance strikeout whiff! Body twisted awkwardly low and hunched forward, wooden bat drooping down behind legs, flustered dizzy embarrassed expression with wincing eyes and one tiny blue sweat drop on cheek, cap slightly tilted.
```

### [야구 투수·소품](../../../../../assets/poses/baseball_props.png)

참고 순서는 `chef.png`, `props.png`다. 윗줄은 곰 투수 3자세(대기·와인드업·투구), 아랫줄은 야구공·홈플레이트·빈 화면 전광판이다.

```text
Use case: stylized-concept. Actual transparent PNG game sprite sheet, landscape 1536x1024, invisible EXACT 3-column by 2-row grid of 512x512 cells, exactly SIX isolated game sprites with at least 28px empty transparent padding on ALL four sides inside every cell. Nothing touching or crossing cell boundaries.
Match image 1 and image 2 art style EXACTLY: thick-and-thin warm dark chocolate brown (#492828) hand-inked contours, big clean luminous color shapes, ONE soft cel shadow per shape, a couple crisp white glints. Drawn by the exact same artist as the chef and props. NOT vector icons, NOT 3D, NOT clay, NO texture, NO tiny details, NO text, NO numbers, NO letters, NO motion lines, NO sparkles, NO floor, NO cast shadows, NO white sticker borders, NO grid lines. True transparent alpha.
TOP ROW: ONE identical cute chubby round cartoon bear baseball pitcher facing straight toward the viewer (warm caramel-brown bear with round ears, cream muzzle, wearing a sky-blue #6fa8e8 baseball cap and matching sky-blue & cream baseball jersey with a warm tan leather baseball glove on one paw). Identical character size and feet anchored at the SAME bottom baseline around y=460 in all three top cells.
- TOP LEFT (cell 0 - pitcher idle): Standing upright facing viewer with a cheerful ready smile, both paws tucked holding the baseball glove at chest.
- TOP CENTER (cell 1 - pitcher wind-up): Winding up to pitch! One leg lifted high up, throwing paw cocked far back behind head holding a small white baseball, determined focused eyes.
- TOP RIGHT (cell 2 - pitcher throw): Pitch follow-through! Lunging forward toward viewer with throwing arm stretched straight out toward the viewer (hand open, ball already thrown), energetic excited expression.
BOTTOM ROW: Three isolated baseball props, each centered in its 512x512 cell:
- BOTTOM LEFT (cell 3 - baseball): ONE large plump white baseball centered in the cell (about 340px diameter), two curved coral-red (#e2674e) stitched seam lines, clean dark brown ink contour, one soft pale blue-gray shadow crescent, one crisp milky highlight. NO face, NO flames, NO motion lines.
- BOTTOM CENTER (cell 4 - home plate): ONE chunky flat white rubber pentagonal baseball home plate seen in shallow perspective from slightly above (wide horizontal shape about 440px wide by 150px tall, centered, flat wide edge at top and angled point pointing forward/down), soft cream-gray bevel edge, warm dark brown hand-inked outline. Clean and simple like the ice mat in image 2.
- BOTTOM RIGHT (cell 5 - retro scoreboard): ONE chunky retro ballpark scoreboard cabinet seen straight from the front (about 420px wide by 300px tall), dusty navy (#3f4467) rounded rectangular frame with cream ivory (#f7ecd8) trim, three small warm yellow (#f3c77b) round bulbs sitting on top, and a flat dark-green (#264d42) COMPLETELY BLANK empty screen panel inside. Absolutely NO letters, NO numbers, NO score text, NO grid inside the green screen.
```

### [야구장 배경](../../../../../assets/sets/set1.png)

참고 순서는 `set3.png`, `set1.png`다. 941×1672로 맞추고 `godot/art/sets/lines.json`의 `"1"`을 `[624, 692]`로 갱신했다.

```text
Use case: stylized-concept. Vertical 9:16 portrait game stage background illustration for a cozy Korean mobile rhythm game (target aspect ratio 9:16, like image 1 and image 2). Match the exact hand-drawn warm Korean animation background style, gentle soft-inked warm dark brown outlines (#492828), soft pastel-warm luminous colors, clean uncluttered shapes, NO text, NO numbers, NO characters, NO players, NO baseballs, NO logos, NO UI.
CRITICAL LAYOUT matching image 1 (set3.png) height zones EXACTLY:
- TOP 0% to 34% (upper background wall): A charming evening/twilight baseball stadium! Soft periwinkle-blue to warm golden-peach sunset sky with a few fluffy cream clouds, two simple cute stadium floodlight towers glowing warmly on the far left and far right, low curved pastel-navy stadium stands silhouette in the distance, a clean bright emerald-green outfield fence, and a flat horizontal strip of soft mowed green grass along the bottom of this upper zone (from about 28% to 34% height) where a pitcher can stand. Keep the center of the upper zone airy and uncluttered.
- MIDDLE 34% to 37.5% (crisp horizontal foreground ledge / border band): One straight, completely horizontal ballpark infield boundary across the full width (a clean hand-drawn cream-white chalk line / low warm tan-and-green grass-to-dirt trim strip, straight and level like the horizontal ledge in image 1 and image 2).
- BOTTOM 37.5% to 100% (large open foreground floor): Clean, calm, uncluttered warm sandy-clay ballpark infield dirt (soft warm tan-peach #e8c9a8 with very gentle diagonal raked sunlight glow along the upper-left and upper-right edges, subtly lighter near the middle, slightly warmer deeper tan toward the bottom). NO bases, NO home plate, NO chalk batter's boxes, NO grass patches, NO distracting textures or objects — keep the entire lower 62% super clean and smooth so foreground characters and UI pop clearly!
```
