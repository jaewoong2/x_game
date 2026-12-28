import { useEffect, useState } from "react";
import { ActivityIndicator, BackHandler, Modal, Platform, ScrollView, Text, View } from "react-native";
import { SafeAreaProvider, SafeAreaView } from "react-native-safe-area-context";
import { StatusBar } from "expo-status-bar";
import Activity from "lucide-react-native/icons/activity";
import ArrowLeft from "lucide-react-native/icons/arrow-left";
import NotebookPen from "lucide-react-native/icons/notebook-pen";
import RefreshCw from "lucide-react-native/icons/refresh-cw";
import X from "lucide-react-native/icons/x";
import { Notes, Player } from "./src/Player";
import type { Case } from "./src/api";
import { Action, c, s, Signal, Tool } from "./src/ui";
import { useGame } from "./src/useGame";

const frame = { width: "100%", maxWidth: 620, alignSelf: "center", flex: 1 } as const;
const page = { paddingHorizontal: 20, paddingTop: 20, paddingBottom: 48, gap: 20 };
const header = { paddingHorizontal: 12, minHeight: 62, borderBottomColor: c.line, borderBottomWidth: 1 };

function Library({ game }: { game: ReturnType<typeof useGame> }) {
  // 새로 받은 목록에는 이전 판본에서 열었던 확인 버튼을 넘기지 않는다.
  const [confirm, setConfirm] = useState<Case | null>(null);
  return (
    <View style={{ gap: 22 }}>
      <View style={{ gap: 6 }}>
        <Text style={s.title} accessibilityRole="header">사건 보관함</Text>
        <Text style={s.caption}>피드를 읽고, 대화를 따라가며 단서를 확인하세요.</Text>
      </View>
      {game.session && <Action solid disabled={game.busy} label="마지막 회차 이어하기" onPress={game.resume} />}
      {!game.cases.length && !game.busy && !game.notice &&
        <Text style={s.caption}>지금 시작할 수 있는 사건이 없습니다.</Text>}
      {game.cases.map(item => (
        <View key={item.case_id} style={s.panel}>
          <Text style={s.overline}>CASE FILE   ·   v{item.version}</Text>
          <Signal />
          <Text style={s.title} accessibilityRole="header">{item.title}</Text>
          <Text style={[s.body, { marginBottom: 6 }]}>{item.description}</Text>
          {game.session && confirm === item ? <>
            <Text style={s.caption}>이어하기는 최근 한 회차만 기억해요. 시작하면 이전 회차로 돌아갈 수 없어요.</Text>
            <Action solid disabled={game.busy} label="이 사건으로 새로 시작"
              accessibilityLabel={`이 사건으로 새로 시작, ${item.title} ${item.version}판, 이전 회차 이어하기 교체`}
              onPress={() => game.start(item)} />
            <Action disabled={game.busy} label="취소" onPress={() => setConfirm(null)} />
          </> :
            <Action solid={!game.session} disabled={game.busy} label={game.session ? "새 회차 시작" : "조사 시작"}
              accessibilityLabel={`${game.session ? "새 회차 시작" : "조사 시작"}, ${item.title} ${item.version}판`}
              onPress={() => game.session ? setConfirm(item) : game.start(item)} />}
        </View>
      ))}
    </View>
  );
}

function Screen() {
  const game = useGame();
  const { state, busy, notice, volatile } = game;
  const [notes, setNotes] = useState(false);
  const leave = () => game.catalog();

  useEffect(() => {
    if (!state || Platform.OS !== "android") return;
    const subscription = BackHandler.addEventListener("hardwareBackPress", () => {
      if (!busy) leave();
      return true;
    });
    return () => subscription.remove();
  }, [state, busy]);

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: c.bg }}>
      <StatusBar style="light" />
      <View style={frame}>
        <View style={[s.row, header]}>
          {state ? <Tool label="사건 목록" onPress={leave} disabled={busy}>
            <ArrowLeft color={c.text} size={22} />
          </Tool> : <Activity size={24} color={c.mint} style={{ marginLeft: 8 }} />}
          <Text style={{ fontSize: 18, fontWeight: "900", letterSpacing: 1.3, color: c.text, flex: 1 }}>DEADFEED</Text>
          {busy && <ActivityIndicator size="small" color={c.mint} accessibilityLabel="불러오는 중" />}
          {state && <Tool label={`단서 노트 ${state.notes.length}개`} onPress={() => setNotes(true)} disabled={busy}>
            <NotebookPen color={c.mint} size={19} />
            <Text style={s.overline}>{state.notes.length}</Text>
          </Tool>}
          <Tool label="새로고침" disabled={busy} onPress={state ? game.resume : leave}>
            <RefreshCw color={c.sub} size={18} />
          </Tool>
        </View>
        {!!notice && <Text accessibilityRole="alert" accessibilityLiveRegion="polite"
          style={[s.caption, { paddingHorizontal: 20, paddingVertical: 10, color: "#ffcb9a", backgroundColor: "#2c211e" }]}>{notice}</Text>}
        <ScrollView key={state ? state.run_id + "-" + state.seq : "home"}
          contentContainerStyle={page} showsVerticalScrollIndicator={false}>
          {volatile && <Text style={s.caption}>이 기기에서 이어하기를 저장할 수 없어요. 앱을 닫으면 현재 회차를 잃을 수 있어요.</Text>}
          {state ? <Player state={state} busy={busy} choose={game.choose} leave={leave} /> : <Library game={game} />}
        </ScrollView>
        {state && <Modal visible={notes} animationType="slide" onRequestClose={() => setNotes(false)}>
          <SafeAreaView style={{ flex: 1, backgroundColor: c.bg }}>
            <View style={frame}>
              <View style={[s.row, header, { justifyContent: "flex-end" }]}>
                <Tool label="노트 닫기" onPress={() => setNotes(false)}><X color={c.text} size={23} /></Tool>
              </View>
              <ScrollView contentContainerStyle={page}><Notes state={state} /></ScrollView>
            </View>
          </SafeAreaView>
        </Modal>}
      </View>
    </SafeAreaView>
  );
}

export default function App() {
  return <SafeAreaProvider><Screen /></SafeAreaProvider>;
}
