import { asyncHandler } from "../utils/asyncHandler.js";
import * as authService from "../services/auth.service.js";
import { firebaseAuth } from "../config/firebase.js";
import { ApiError } from "../utils/ApiError.js";

/**
 * POST /api/auth/login
 * Body:
 * {
 *   "idToken": "firebase-id-token"
 * }
 */
export const login = asyncHandler(async (req, res) => {
  const { idToken } = req.body;

  const user = await authService.login(idToken);

  res.status(200).json({
    success: true,
    message: "Login successful",
    data: user,
  });
});

/**
 * POST /api/auth/admin-reset-check
 * Body: { "email": "someone@example.com" }
 *
 * Gatekeeper for the admin website's "Forgot password?" flow: a password-reset
 * email should only be sent to real admin accounts. The client can't read
 * another user's custom claims, so it asks the backend first. We reply ok:true
 * only when the email belongs to an account that holds the `admin` claim; for
 * anything else we return 403 so the UI can say "This email is not an admin."
 */
export const adminResetCheck = asyncHandler(async (req, res) => {
  const email = (req.body?.email || "").toString().trim().toLowerCase();
  if (!email || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
    throw ApiError.badRequest("Enter a valid email address.");
  }

  let isAdmin = false;
  try {
    const user = await firebaseAuth.getUserByEmail(email);
    isAdmin = user.customClaims?.admin === true;
  } catch (e) {
    if (e.code !== "auth/user-not-found") throw e;
    // Unknown email → treat as not an admin (handled below).
  }

  if (!isAdmin) {
    throw ApiError.forbidden("This email is not an admin account.");
  }

  res.status(200).json({ success: true, message: "Admin account verified." });
});

/**
 * GET /api/auth/me
 * Header:
 * Authorization: Bearer <firebase_token>
 */
export const me = asyncHandler(async (req, res) => {
  const user = await authService.getCurrentUser(req.user.uid);

  res.status(200).json({
    success: true,
    data: user,
  });
});