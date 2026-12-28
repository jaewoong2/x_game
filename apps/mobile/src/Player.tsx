import { useState } from "react";
import { Text, View } from "react-native";
import CornerDownRight from "lucide-react-native/icons/corner-down-right";
import Flag from "lucide-react-native/icons/flag";
import LockKeyhole from "lucide-react-native/icons/lock-keyhole";
import MessagesSquare from "lucide-react-native/icons/messages-square";
import NotebookPen from "lucide-react-native/icons/notebook-pen";
import type { State } from "./api";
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

export function Player({ state, busy, choose, leave }: {
  state: State; busy: boolean; choose: (id: string) => void; leave: () => void;
}) {
  const end = state.scene.kind === "ending";
  return (
    <View style={s.stack}>
      <Text style={s.overline}>{end ? "ENDING" : state.title}   ·   v{state.version}</Text>
      <Text style={s.title} accessibilityRole="header">{state.scene.title}</Text>
      {(end || state.seq === 0) && <Signal />}
      <Text style={s.body}>{state.scene.body}</Text>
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
