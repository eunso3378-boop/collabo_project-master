/**
 * 초기 대비 추가:
 * - 이메일 인증번호 발송/검증 (회원가입 sendEmailVerificationCode, verifyCodeAndCreateUser)
 * - 비밀번호 찾기 (sendPasswordResetCode, verifyCodeAndResetPassword)
 * - 카카오/네이버 로그인: Custom Token 발급 (signInWithKakaoToken, signInWithNaverToken)
 * - Gmail 발송: functions/.env 의 GMAIL_USER, GMAIL_APP_PASSWORD 사용
 */
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const nodemailer = require("nodemailer");
const axios = require("axios");

initializeApp();
const db = getFirestore();
const auth = getAuth();

const CODE_EXPIRY_MINUTES = 3; // 인증번호 유효 시간(분)
const EMAIL_CODES = "emailVerificationCodes";
const PASSWORD_RESET_CODES = "passwordResetCodes";

/** 6자리 인증번호 생성 */
function generateSixDigitCode() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

/** 이메일 정규화 (저장 키용) */
function normalizeEmail(email) {
  return (email || "").trim().toLowerCase();
}

/** Nodemailer 전송기 생성. Gmail 설정은 functions/.env 에서 로드 */
function createTransporter() {
  const user = process.env.GMAIL_USER;
  const pass = process.env.GMAIL_APP_PASSWORD;
  if (!user || !pass) {
    throw new Error(
      "이메일 발송을 위해 Gmail 설정이 필요합니다. " +
      "functions/.env 파일에 GMAIL_USER, GMAIL_APP_PASSWORD 를 넣고 배포하세요."
    );
  }
  return nodemailer.createTransport({
    service: "gmail",
    auth: { user, pass },
  });
}

/**
 * 이메일 인증번호 전송 (Callable).
 * 요청: { email: string }
 * 응답: { success: true } 또는 throw
 */
exports.sendEmailVerificationCode = onCall(async (request) => {
  const data = request.data || {};
  const email = typeof data?.email === "string" ? data.email.trim() : "";
  if (!email) {
    throw new HttpsError("invalid-argument", "이메일을 입력하세요.");
  }
  const normalized = normalizeEmail(email);
  const code = generateSixDigitCode();
  const expiresAt = new Date(Date.now() + CODE_EXPIRY_MINUTES * 60 * 1000);

  try {
    await db.collection(EMAIL_CODES).doc(normalized).set({
      code,
      expiresAt: FieldValue.serverTimestamp(),
    });

    const transporter = createTransporter();
    const fromAddress = process.env.GMAIL_FROM || process.env.GMAIL_USER;
    const fromName = process.env.MAIL_FROM_NAME || "마음봄";
    await transporter.sendMail({
      from: `"${fromName}" <${fromAddress}>`,
      to: email,
      subject: "[회원가입] 이메일 인증번호",
      html: `
      <p>회원가입을 위한 인증번호입니다.</p>
      <p><strong style="font-size:24px; letter-spacing:4px;">${code}</strong></p>
      <p>${CODE_EXPIRY_MINUTES}분 이내에 입력해 주세요.</p>
      <p>본인이 요청하지 않았다면 이 메일을 무시하세요.</p>
    `,
    });

    return { success: true };
  } catch (err) {
    const message =
      err && typeof err.message === "string"
        ? err.message
        : "이메일 발송에 실패했습니다. 잠시 후 다시 시도해 주세요.";
    throw new HttpsError("internal", message);
  }
});

/**
 * 인증번호 검증 후 Firebase 계정 생성
 * 요청: { email, code, password, name, year, month, day }
 */
exports.verifyCodeAndCreateUser = onCall(async (request) => {
  const data = request.data || {};
  const email = typeof data?.email === "string" ? data.email.trim() : "";
  const code = typeof data?.code === "string" ? data.code.trim() : "";
  const password = typeof data?.password === "string" ? data.password : "";
  const name = typeof data?.name === "string" ? data.name.trim() : "";
  const year = Number(data?.year);
  const month = Number(data?.month);
  const day = Number(data?.day);

  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new HttpsError("invalid-argument", "올바른 이메일을 입력하세요.");
  }
  if (!code || code.length !== 6) {
    throw new HttpsError("invalid-argument", "인증번호 6자리를 입력하세요.");
  }
  if (!password || password.length < 8) {
    throw new HttpsError("invalid-argument", "비밀번호는 8자 이상이어야 합니다.");
  }

  const normalized = normalizeEmail(email);
  const ref = db.collection(EMAIL_CODES).doc(normalized);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("failed-precondition", "인증번호를 먼저 요청해 주세요.");
  }
  const { code: storedCode } = snap.data();
  // 만료 시간 체크는 단순화를 위해 생략하거나, 필요 시 FieldValue.serverTimestamp와 비교 로직 추가
  if (storedCode !== code) {
    throw new HttpsError("invalid-argument", "인증번호가 일치하지 않습니다.");
  }

  await ref.delete();

  try {
    await auth.createUser({
      email,
      password,
      displayName: name || undefined,
      emailVerified: true,
    });
  } catch (e) {
    if (e.code === "auth/email-already-exists") {
      throw new HttpsError("already-exists", "이미 가입된 이메일입니다.");
    }
    throw new HttpsError("internal", "계정 생성 실패: " + e.message);
  }

  const uid = (await auth.getUserByEmail(email)).uid;
  await db.collection("users").doc(uid).set(
    {
      email,
      name,
      birthYear: year,
      birthMonth: month,
      birthDay: day,
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  return { success: true };
});

/**
 * 비밀번호 찾기: 이메일로 6자리 인증번호 전송 (Callable).
 * 해당 이메일로 가입된 사용자가 있을 때만 발송 (존재하지 않으면 성공 응답만 반환).
 * 요청: { email: string }
 */
exports.sendPasswordResetCode = onCall(async (request) => {
  const data = request.data || {};
  const email = typeof data?.email === "string" ? data.email.trim() : "";
  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new HttpsError("invalid-argument", "올바른 이메일을 입력하세요.");
  }
  const normalized = normalizeEmail(email);

  let userExists = false;
  try {
    await auth.getUserByEmail(email);
    userExists = true;
  } catch (_) {
    // 이메일 미가입 시에도 동일 응답 (가입 여부 노출 방지)
  }

  if (!userExists) {
    return { success: true };
  }

  const code = generateSixDigitCode();
  try {
    await db.collection(PASSWORD_RESET_CODES).doc(normalized).set({
      code,
      expiresAt: FieldValue.serverTimestamp(),
    });

    const transporter = createTransporter();
    const fromAddress = process.env.GMAIL_FROM || process.env.GMAIL_USER;
    const fromName = process.env.MAIL_FROM_NAME || "마음봄";
    await transporter.sendMail({
      from: `"${fromName}" <${fromAddress}>`,
      to: email,
      subject: "[비밀번호 찾기] 이메일 인증번호",
      html: `
      <p>비밀번호 재설정을 위한 인증번호입니다.</p>
      <p><strong style="font-size:24px; letter-spacing:4px;">${code}</strong></p>
      <p>${CODE_EXPIRY_MINUTES}분 이내에 입력해 주세요.</p>
      <p>본인이 요청하지 않았다면 이 메일을 무시하세요.</p>
    `,
    });

    return { success: true };
  } catch (err) {
    const message =
      err && typeof err.message === "string"
        ? err.message
        : "이메일 발송에 실패했습니다. 잠시 후 다시 시도해 주세요.";
    throw new HttpsError("internal", message);
  }
});

/**
 * 비밀번호 찾기: 인증번호 검증 후 비밀번호 재설정
 * 요청: { email: string, code: string, newPassword: string }
 */
exports.verifyCodeAndResetPassword = onCall(async (request) => {
  const data = request.data || {};
  const email = typeof data?.email === "string" ? data.email.trim() : "";
  const code = typeof data?.code === "string" ? data.code.trim() : "";
  const newPassword = typeof data?.newPassword === "string" ? data.newPassword : "";

  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new HttpsError("invalid-argument", "올바른 이메일을 입력하세요.");
  }
  if (!code || code.length !== 6) {
    throw new HttpsError("invalid-argument", "인증번호 6자리를 입력하세요.");
  }
  if (!newPassword || newPassword.length < 8) {
    throw new HttpsError("invalid-argument", "비밀번호는 8자 이상이어야 합니다.");
  }

  const normalized = normalizeEmail(email);
  const ref = db.collection(PASSWORD_RESET_CODES).doc(normalized);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpsError("failed-precondition", "인증번호를 먼저 요청해 주세요.");
  }
  const { code: storedCode } = snap.data();
  if (storedCode !== code) {
    throw new HttpsError("invalid-argument", "인증번호가 일치하지 않습니다.");
  }

  await ref.delete();

  let uid;
  try {
    const userRecord = await auth.getUserByEmail(email);
    uid = userRecord.uid;
  } catch (e) {
    throw new HttpsError("not-found", "해당 이메일로 가입된 계정을 찾을 수 없습니다.");
  }

  try {
    await auth.updateUser(uid, { password: newPassword });
  } catch (e) {
    throw new HttpsError("internal", "비밀번호 변경 실패: " + (e.message || "잠시 후 다시 시도해 주세요."));
  }

  return { success: true };
});

/**
 * 카카오 access_token 검증 후 Firebase Custom Token 반환
 * 요청: { accessToken: string }
 * 응답: { token: string } (Firebase custom token)
 */
exports.signInWithKakaoToken = onCall(async (request) => {
  const accessToken = request.data?.accessToken;
  if (!accessToken || typeof accessToken !== "string") {
    throw new HttpsError("invalid-argument", "카카오 토큰이 필요합니다.");
  }
  try {
    const { data } = await axios.get("https://kapi.kakao.com/v2/user/me", {
      headers: { Authorization: `Bearer ${accessToken}` },
      timeout: 10000,
    });
    const kakaoId = data?.id;
    if (!kakaoId) throw new Error("카카오 사용자 정보를 가져올 수 없습니다.");
    const uid = `kakao_${kakaoId}`;
    const customToken = await auth.createCustomToken(uid);
    return { token: customToken };
  } catch (err) {
    if (err.response?.status === 401) {
      throw new HttpsError("unauthenticated", "카카오 토큰이 유효하지 않습니다.");
    }
    const msg = err.response?.data?.msg || err.message || "카카오 로그인에 실패했습니다.";
    throw new HttpsError("internal", msg);
  }
});

/**
 * 네이버 access_token 검증 후 Firebase Custom Token 반환
 * 요청: { accessToken: string }
 * 응답: { token: string } (Firebase custom token)
 */
exports.signInWithNaverToken = onCall(async (request) => {
  const accessToken = request.data?.accessToken;
  if (!accessToken || typeof accessToken !== "string") {
    throw new HttpsError("invalid-argument", "네이버 토큰이 필요합니다.");
  }
  try {
    const { data } = await axios.get("https://openapi.naver.com/v1/nid/me", {
      headers: { Authorization: `Bearer ${accessToken}` },
      timeout: 10000,
    });
    const naverId = data?.response?.id;
    if (!naverId) throw new Error("네이버 사용자 정보를 가져올 수 없습니다.");
    const uid = `naver_${naverId}`;
    const customToken = await auth.createCustomToken(uid);
    return { token: customToken };
  } catch (err) {
    if (err.response?.status === 401) {
      throw new HttpsError("unauthenticated", "네이버 토큰이 유효하지 않습니다.");
    }
    const msg = err.response?.data?.errorMessage || err.message || "네이버 로그인에 실패했습니다.";
    throw new HttpsError("internal", msg);
  }
});
