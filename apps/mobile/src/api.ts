import { Platform } from "react-native";
import { createApi } from "./transport";
export { ApiError, type Case, type State, type Proof, type Challenge, type Session } from "./transport";

const host = Platform.OS === "android" ? "10.0.2.2" : "127.0.0.1";
export const origin = (process.env.EXPO_PUBLIC_API_URL?.trim() || `http://${host}:8000`).replace(/\/+$/, "");
export const api = createApi(origin);
