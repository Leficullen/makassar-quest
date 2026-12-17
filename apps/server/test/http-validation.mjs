import assert from "node:assert/strict";
import { once } from "node:events";
import test from "node:test";
import express from "express";
import { z } from "zod";
import { errorHandler, requestId, validateBody } from "../src/http.ts";

test("the request validator accepts typed input and formats invalid request errors", async (t) => {
  const app = express();
  app.use(requestId, express.json());
  app.post("/test", validateBody(z.object({ name: z.string().trim().min(1) })), (req, res) => {
    res.json(req.body);
  });
  app.use(errorHandler);
  const server = app.listen(0, "127.0.0.1");
  t.after(() => server.close());
  await once(server, "listening");
  const endpoint = `http://127.0.0.1:${server.address().port}/test`;
  const post = (body) => fetch(endpoint, {
    method: "POST", headers: { "content-type": "application/json" }, body,
  });

  const valid = await post('{"name":" Makassar " }');
  assert.equal(valid.status, 200);
  assert.deepEqual(await valid.json(), { name: "Makassar" });
  for (const input of ['{"name":5}', '{malformed']) {
    const response = await post(input);
    assert.equal(response.status, 400);
    const { error } = await response.json();
    assert.equal(error.code, "INVALID_INPUT");
    assert.equal(error.requestId, response.headers.get("x-request-id"));
  }
});
