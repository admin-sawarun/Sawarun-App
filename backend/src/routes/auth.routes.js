import { Router } from "express";
import { login, me, adminResetCheck } from "../controllers/auth.controller.js";
import { requireAuth } from "../middleware/auth.js";

const router = Router();

// Login (Google / Phone OTP / Apple)
// Flutter Firebase ID Token bhejega
router.post("/login", login);

// Admin "Forgot password?" gate: only real admin emails may get a reset link.
router.post("/admin-reset-check", adminResetCheck);

// Current logged-in user
router.get("/me", requireAuth, me);

export default router;