import { randomUUID } from "node:crypto";
import type { ErrorRequestHandler, RequestHandler, Response } from "express";
import { z } from "zod";

export const requestId: RequestHandler = (_req, res, next) => {
  res.locals.requestId = randomUUID();
  res.set("X-Request-Id", res.locals.requestId);
  next();
};

export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly details?: Record<string, unknown>;

  constructor(status: number, code: string, message: string, details?: Record<string, unknown>) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

export function sendError(
  res: Response, status: number, code: string, message: string, details?: Record<string, unknown>,
) {
  res.status(status).json({ error: { code, message, requestId: res.locals.requestId, details } });
}

export function validateBody(schema: z.ZodType): RequestHandler {
  return (req, res, next) => {
    const result = schema.safeParse(req.body);
    if (!result.success) {
      sendError(res, 400, "INVALID_INPUT", "Isi permintaan tidak valid.");
      return;
    }
    req.body = result.data;
    next();
  };
}

export const errorHandler: ErrorRequestHandler = (error, _req, res, next) => {
  if (res.headersSent) {
    next(error);
    return;
  }
  if (error instanceof ApiError) {
    sendError(res, error.status, error.code, error.message, error.details);
    return;
  }
  if (error.type === "entity.parse.failed" || error instanceof z.ZodError) {
    sendError(res, 400, "INVALID_INPUT", "Isi permintaan tidak valid.");
    return;
  }
  if (error.type === "entity.too.large") {
    sendError(res, 413, "PAYLOAD_TOO_LARGE", "Isi permintaan terlalu besar.");
    return;
  }
  console.error("Unexpected request failure", { requestId: res.locals.requestId });
  sendError(res, 500, "INTERNAL_ERROR", "Terjadi kesalahan pada server.");
};
