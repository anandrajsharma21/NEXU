"use strict";

const express = require("express");
const { initializeApp } = require("firebase-admin/app");

const projectId = "nexu-beta-anandraj";

if (process.env.GOOGLE_CLOUD_PROJECT !== projectId) {
  throw new Error("Beta project configuration required.");
}

if (process.env.FIRESTORE_EMULATOR_HOST ||
    process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  throw new Error("Emulator configuration is not allowed.");
}

initializeApp({ projectId });

const functions = require("./lib/index.js");
const app = express();

app.disable("x-powered-by");

app.use((req, res, next) => {
  res.setHeader("Cache-Control", "no-store");
  res.setHeader("X-Content-Type-Options", "nosniff");
  next();
});

app.use(express.json({ limit: "1mb" }));

const routes = Object.entries(functions).filter(
  ([name, handler]) =>
    typeof handler === "function" &&
    typeof handler.run === "function"
);

app.get("/health", (req, res) => {
  res.json({
    status: "ok",
    environment: "beta",
    functions: routes.length
  });
});

for (const [name, handler] of routes) {
  app.post("/" + name, async (req, res, next) => {
    if (!/^Bearer \S+$/.test(req.headers.authorization || "")) {
      return res.status(401).json({
        error: {
          status: "UNAUTHENTICATED",
          message: "Sign in first."
        }
      });
    }

    try {
      await handler(req, res);
    } catch (error) {
      next(error);
    }
  });
}

app.use((req, res) => {
  res.status(404).json({
    error: {
      status: "NOT_FOUND",
      message: "Endpoint not found."
    }
  });
});

app.use((err, req, res, next) => {
  if (res.headersSent) return next(err);

  const status = err.status === 413 ? 413 :
    err.status === 400 ? 400 : 500;

  res.status(status).json({
    error: {
      status: status === 413 ? "RESOURCE_EXHAUSTED" :
        status === 400 ? "INVALID_ARGUMENT" : "INTERNAL",
      message: "Request failed."
    }
  });
});

const port = Number(process.env.PORT || 8080);
const host = process.env.HOST || "127.0.0.1";

app.listen(port, host, () => {
  console.log("NEXU Beta API running on " + host + ":" + port);
  console.log("Available functions: " + routes.length);
});
