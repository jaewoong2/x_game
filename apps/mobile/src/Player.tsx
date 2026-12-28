import { useState } from "react";
import { Text, View } from "react-native";
import CornerDownRight from "lucide-react-native/icons/corner-down-right";
import Flag from "lucide-react-native/icons/flag";
import LockKeyhole from "lucide-react-native/icons/lock-keyhole";
import MessagesSquare from "lucide-react-native/icons/messages-square";
import NotebookPen from "lucide-react-native/icons/notebook-pen";
import type { State, Challenge, Proof } from "./api";
import { Action, c, s, Signal } from "./ui";

function Mission({ mission }: { mission: State["missions"][number] }) {
  const [shown, setShown] = useState(0);
  const total = mission.hints.length;
  return (
    <View style={[s.panel, { backgroundColor: c.purpleBg }]}>
      <View style={s.row}>
        <Flag color={c.purple} size={16} />
        <Text style={[s.label, { color: c.purple }]}>미션</Text>
      </View>
      <Text style={s.heading} accessibilityRole="header">{mission.title}</Text>
      <Text style={s.body}>{mission.question}</Text>
      {mission.hints.slice(0, shown).map((hint, i) => (
        <Text key={i} accessibilityLiveRegion="polite" style={[s.caption, { color: c.purple }]}>힌트 {i + 1}  {hint}</Text>
      ))}
      {shown < total && <Action label={`힌트 보기  ${shown + 1} / ${total}`}
        accessibilityLabel={`힌트 보기 ${shown + 1} / ${total}, ${mission.title}`}
        onPress={() => setShown(previous => Math.min(previous + 1, total))} />}
    </View>
  );
}

export function Notes({ state }: { state: State }) {
  return (
    <View style={s.stack}>
      <Text style={s.overline}>{state.title}</Text>
      <Text style={s.title} accessibilityRole="header">단서 노트  {state.notes.length}</Text>
      {!state.notes.length && <Text style={s.caption}>조사를 진행하면 확인한 단서가 여기에 쌓입니다.</Text>}
      {[...state.notes].reverse().map(note => (
        <View key={note.id} style={s.panel}>
          <View style={s.row}>
            <NotebookPen size={18} color={c.mint} />
            <Text style={[s.heading, { flex: 1 }]} accessibilityRole="header">{note.title}</Text>
          </View>
          <Text style={s.body}>{note.fact}</Text>
          {!!note.limit && <>
            <View style={s.divider} />
            <Text style={s.caption}>{note.limit}</Text>
          </>}
        </View>
      ))}
    </View>
  );
}

function Board({ state, challenge, busy, choose }: {
  state: State; challenge: Challenge; busy: boolean; choose: (proof: Proof) => void;
}) {
  const [open, setOpen] = useState(false);
  const [picked, setPicked] = useState<string[]>([]);
  const full = picked.length === challenge.count;
  const title = "단서 연결 · " + challenge.title;
  return (
    <View style={s.stack}>
      <Action label={open ? title + " 접기" : title + "  ·  " + challenge.count + "개"}
        onPress={() => setOpen(value => !value)} disabled={busy} />
      {open && <View style={s.stack}>
        {!state.missions.some(item => item.id === challenge.id) && <Text style={s.body}>{challenge.question}</Text>}
        <Text style={s.caption}>관련 단서를 {challenge.count}개 고르세요. 다시 누르면 선택을 취소해요.</Text>
        {[...state.notes].reverse().map(note => {
          const selected = picked.includes(note.id);
          return <View key={note.id} style={{ gap: 5 }}>
            <Action label={(selected ? "✓  " : "") + note.title} solid={selected}
              accessibilityLabel={note.title + (selected ? " 선택 취소" : " 선택")}
              disabled={busy || (full && !selected)}
              onPress={() => setPicked(previous => previous.includes(note.id)
                ? previous.filter(id => id !== note.id) : previous.length < challenge.count ? [...previous, note.id] : previous)} />
            {selected && <Text style={s.caption}>{note.fact}</Text>}
          </View>;
        })}
        <Action label={`연결 확인  ${picked.length} / ${challenge.count}`} solid disabled={!full || busy}
          onPress={() => choose({ mission_id: challenge.id, note_ids: picked })} />
      </View>}
    </View>
  );
}

export function Player({ state, busy, choose, leave }: {
  state: State; busy: boolean; choose: (id: string | Proof) => void; leave: () => void;
}) {
  const end = state.scene.kind === "ending";
  const info = state.investigation;
  return (
    <View style={s.stack}>
      <Text style={s.overline}>{end ? "ENDING" : state.title}   ·   v{state.version}</Text>
      <Text style={s.title} accessibilityRole="header">{state.scene.title}</Text>
      {(end || state.seq === 0) && <Signal />}
      <Text style={s.body}>{state.scene.body}</Text>
      {info && state.seq === 0 && <Text style={s.caption}>피드와 DM에서 단서를 모으세요. 근거가 모이면 단서 연결에 도전할 수 있어요.</Text>}
      {info && info.new_notes > 0 && <Text style={s.overline}>단서 +{info.new_notes}  ·  {state.notes.slice(-info.new_notes).map(n => n.title).join(" / ")}</Text>}
      {info && !!info.earned && <Text accessibilityLiveRegion="polite" style={s.overline}>✓ 근거 연결 성공 · {info.earned}</Text>}
      {info && end && <View style={s.panel}>
        <Text style={s.heading}>내 조사 기록</Text>
        <Text style={s.body}>단서 {state.notes.length}개  ·  근거 연결 {info.solved.length}건</Text>
        {info.solved.map((title, index) => <Text key={index} style={s.overline}>✓ {title}</Text>)}
        {info.challenges.length > 0 && <Text style={s.caption}>아래에서 남은 단서를 연결해 기록을 완성할 수 있어요.</Text>}
      </View>}
      {state.posts.length > 0 && <>
        <View style={[s.row, { marginTop: 14 }]}>
          <MessagesSquare size={16} color={c.mint} />
          <Text style={s.label}>공개 피드</Text>
        </View>
        {state.posts.map(post => (
          <View key={post.id} style={[s.panel, post.parent ? { marginLeft: 16 } : null]}>
            <View style={[s.row, { flexWrap: "wrap" }]}>
              {!!post.parent && <CornerDownRight size={15} color={c.sub} accessibilityLabel="답글" />}
              <Text style={[s.body, { fontWeight: "700" }]}>{post.name}</Text>
              <Text style={s.caption}>{post.handle}</Text>
              <Text style={[s.label, { marginLeft: "auto" }]}>{post.time}</Text>
            </View>
            <Text style={s.body}>{post.body}</Text>
          </View>
        ))}
      </>}
      {state.dms.map(dm => (
        <View key={dm.id} style={s.stack}>
          <View style={[s.row, { marginTop: 14 }]}>
            <LockKeyhole size={15} color={c.purple} />
            <Text style={s.label}>{dm.name} · DM</Text>
          </View>
          {dm.question ? <View style={[s.panel, { alignSelf: "flex-end", backgroundColor: c.purpleBg, maxWidth: "90%", borderBottomRightRadius: 4 }]}>
            <Text style={s.body}>{dm.question}</Text>
          </View> : null}
          <View style={[s.panel, { alignSelf: "flex-start", maxWidth: "90%", borderTopLeftRadius: 4 }]}>
            <Text style={s.body}>{dm.reply}</Text>
          </View>
        </View>
      ))}
      {state.missions.map(mission => <Mission key={mission.id} mission={mission} />)}
      {info?.challenges.map(item => <Board key={item.id} challenge={item} state={state} busy={busy} choose={choose} />)}
      <View style={{ gap: 10, marginTop: 16 }}>
        {state.choices.length > 1 && <Text style={s.label}>다음 행동</Text>}
        {state.choices.map(choice => (
          <Action key={choice.id} label={choice.label} onPress={() => choose(choice.id)}
            disabled={busy} solid={state.choices.length === 1} />
        ))}
        {end && <Action label="사건 목록으로" solid disabled={busy} onPress={leave} />}
      </View>
    </View>
  );
}
