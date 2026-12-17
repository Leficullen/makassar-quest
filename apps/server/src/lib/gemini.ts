import { createGeminiClient } from "../modules/ai/gemini";

export const gemini = createGeminiClient({
  apiKey: process.env.GEMINI_API_KEY,
  model: process.env.GEMINI_MODEL || "gemini-2.5-flash",
});
