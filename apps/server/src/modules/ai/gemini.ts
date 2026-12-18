import { z } from "zod";

const envelope = z.object({
  candidates: z.array(z.object({
    content: z.object({ parts: z.array(z.object({ text: z.string().optional(), thought: z.boolean().optional() })) }),
  })),
});

type Part = { text: string } | { inlineData: { mimeType: string; data: string } };

export class GeminiFailure extends Error {
  constructor(readonly code: string, readonly retryable = false) {
    super(code);
  }
}

export function createGeminiClient(config: {
  apiKey?: string;
  model: string;
  request?: typeof fetch;
  attemptTimeoutMs?: number;
  overallTimeoutMs?: number;
}) {
  const request = config.request ?? fetch;
  const attemptTimeout = config.attemptTimeoutMs ?? 12_000;
  const overallTimeout = config.overallTimeoutMs ?? 15_000;

  return async (instruction: string, parts: Part[], schema: object): Promise<unknown> => {
    if (!config.apiKey) throw new GeminiFailure("GEMINI_NOT_CONFIGURED");
    const deadline = performance.now() + overallTimeout;
    for (let attempt = 0; attempt < 2; attempt++) {
      const remaining = deadline - performance.now();
      if (remaining <= 0) throw new GeminiFailure("GEMINI_TIMEOUT");
      const signal = AbortSignal.timeout(Math.max(1, Math.floor(Math.min(remaining, attemptTimeout))));
      try {
        const response = await request(
          `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(config.model)}:generateContent`,
          {
            method: "POST",
            signal,
            headers: { "Content-Type": "application/json", "x-goog-api-key": config.apiKey },
            body: JSON.stringify({
              systemInstruction: { parts: [{ text: instruction }] },
              contents: [{ role: "user", parts }],
              generationConfig: { responseMimeType: "application/json", responseJsonSchema: schema },
            }),
          },
        );
        if (!response.ok) {
          await response.body?.cancel();
          throw new GeminiFailure("GEMINI_UNAVAILABLE", response.status === 429 || response.status >= 500);
        }
        const payload = envelope.safeParse(await response.json());
        const result = payload.data?.candidates[0]?.content.parts
          .filter((part) => !part.thought).map((part) => part.text ?? "").join("");
        if (!result || result.length > 12_000) {
          throw new GeminiFailure("GEMINI_INVALID_OUTPUT");
        }
        try {
          return JSON.parse(result);
        } catch {
          throw new GeminiFailure("GEMINI_INVALID_OUTPUT");
        }
      } catch (error) {
        const failure = error instanceof GeminiFailure ? error
          : signal.aborted ? new GeminiFailure("GEMINI_TIMEOUT", true)
          : new GeminiFailure("GEMINI_UNAVAILABLE", true);
        if (!failure.retryable || attempt === 1) throw failure;
      }
    }
    throw new GeminiFailure("GEMINI_TIMEOUT");
  };
}

export type GeminiClient = ReturnType<typeof createGeminiClient>;
