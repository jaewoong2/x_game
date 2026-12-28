import { Platform } from "react-native";
import * as SecureStore from "expo-secure-store";
import { origin, type Session } from "./api";

// Only the latest pointer is kept locally. The server owns all gameplay state.
const key = "deadfeed.current.v1";
export async function remember(s: Session): Promise<void> {
  const value = JSON.stringify(s);
  if (Platform.OS === "web") sessionStorage.setItem(key, value);
  else await SecureStore.setItemAsync(key, value);
}

export async function readSession(): Promise<Session | null> {
  const value = Platform.OS === "web" ? sessionStorage.getItem(key) : await SecureStore.getItemAsync(key);
  if (!value) return null;
  const data = JSON.parse(value);
  if (data?.origin !== origin || typeof data.run_id !== "string" || typeof data.token !== "string") {
    return null;
  }
  return { origin, run_id: data.run_id, token: data.token };
}
