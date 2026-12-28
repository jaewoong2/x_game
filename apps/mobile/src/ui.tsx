import type { ReactNode } from "react";
import { Pressable, StyleSheet, Text, View } from "react-native";
import Svg, { Defs, LinearGradient, Path, Stop } from "react-native-svg";
import ArrowRight from "lucide-react-native/icons/arrow-right";

export const c = {
  bg: "#0b0c11", panel: "#171820", line: "#2b2d37", text: "#f5f6fb",
  sub: "#b0b2c4", mint: "#7af6c4", purple: "#c7b1ff", purpleBg: "#29233c",
};

export const s = StyleSheet.create({
  row: { flexDirection: "row", alignItems: "center", gap: 8 },
  panel: { backgroundColor: c.panel, borderRadius: 20, padding: 18, gap: 12 },
  stack: { gap: 14 },
  label: { fontSize: 12, color: c.sub, fontWeight: "700", letterSpacing: 0.5 },
  overline: { fontSize: 12, color: c.mint, fontWeight: "800", letterSpacing: 1.3 },
  title: { fontSize: 29, lineHeight: 38, fontWeight: "800", color: c.text, letterSpacing: -0.75 },
  heading: { fontSize: 18, lineHeight: 26, fontWeight: "700", color: c.text },
  body: { fontSize: 16, color: c.text, lineHeight: 26 },
  caption: { fontSize: 14, color: c.sub, lineHeight: 22 },
  divider: { height: 1, backgroundColor: c.line },
  btn: { paddingHorizontal: 17, paddingVertical: 14, minHeight: 52, borderWidth: 1, borderRadius: 15 },
  btnLabel: { fontSize: 16, fontWeight: "700", lineHeight: 23, flex: 1 },
});

export function Action({ label, accessibilityLabel = label, onPress, solid = false, disabled = false }: {
  label: string; accessibilityLabel?: string; onPress: () => void; solid?: boolean; disabled?: boolean;
}) {
  return (
    <Pressable accessibilityRole="button" accessibilityLabel={accessibilityLabel}
      disabled={disabled} accessibilityState={{ disabled }}
      onPress={onPress}
      style={({ pressed }) => [s.row, s.btn, {
        backgroundColor: solid ? c.mint : c.panel, borderColor: solid ? c.mint : c.line,
        opacity: disabled ? 0.5 : pressed ? 0.72 : 1,
      }]}>
      <Text style={[s.btnLabel, { color: solid ? c.bg : c.text }]}>{label}</Text>
      <ArrowRight size={19} color={solid ? c.bg : c.mint} />
    </Pressable>
  );
}

export function Tool({ label, onPress, disabled, children }: {
  label: string; onPress: () => void; disabled?: boolean; children: ReactNode;
}) {
  return (
    <Pressable onPress={onPress} accessibilityRole="button" accessibilityLabel={label}
      disabled={disabled} accessibilityState={{ disabled }}
      style={({ pressed }) => [s.row, {
        minHeight: 44, minWidth: 44, justifyContent: "center", borderRadius: 14,
        backgroundColor: pressed ? c.line : "transparent", opacity: disabled ? 0.5 : 1,
      }]}>
      {children}
    </Pressable>
  );
}

// Decorative signal only, never a clue. No case-specific image is packed into the app.
const wave = Array.from({ length: 81 }, (_, i) => {
  const x = i * 4;
  const envelope = Math.sin(Math.PI * i / 80) ** 2;
  const amplitude = 2 + envelope * (8 + 23 * Math.abs(Math.sin(i * 7.3) * Math.cos(i * 2.4)));
  return `M${x} ${35 - amplitude}v${amplitude * 2}`;
}).join(" ");

export function Signal() {
  return (
    <View accessible={false} importantForAccessibility="no-hide-descendants">
      <Svg height={68} width="100%" viewBox="0 0 320 70" preserveAspectRatio="none">
        <Defs>
          <LinearGradient id="ink" x1="0%" x2="100%" y1="0%" y2="0%">
            <Stop offset="0%" stopColor={c.purple} stopOpacity={0.2} />
            <Stop offset="38%" stopColor={c.purple} />
            <Stop offset="65%" stopColor={c.mint} />
            <Stop offset="100%" stopColor={c.mint} stopOpacity={0.2} />
          </LinearGradient>
        </Defs>
        <Path d={wave} stroke="url(#ink)" strokeWidth={2} strokeLinecap="round" />
      </Svg>
    </View>
  );
}
