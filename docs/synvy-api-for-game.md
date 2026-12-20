# Synvy ↔ Game Room Launcher: API contract

Give this file to Synvy's builder (Google AI Studio). It describes exactly what the Game Room Launcher desktop game sends to Synvy and what it needs back. If Synvy follows it, the game's in-game Synvy character can sign in, show and edit tasks, give tasks to friends, and pop up an alert when someone gives you a task.

The game's code is the source of truth for this file: `scripts/synvy/synvy_client.gd`. The game's offline test server, `tests/mock_synvy.py`, implements the same contract.

---

## Instructions for the AI Studio agent

> Add (or keep) a JSON REST API in Synvy that matches this document exactly: the same paths, methods, field names, status codes and response shapes. Do not rename fields, and do not wrap responses differently. A desktop game client depends on them. Keep everything the Synvy web app already does working. Where Synvy already has one of these endpoints, change it only as much as it takes to match. Use the existing database and auth. Never return password hashes. Then run the checklist at the end of this file.

---

## 1. Basics

| Thing | Value |
|---|---|
| Base URL | `https://synvy.vercel.app` (the player can change it in the game's Settings) |
| Request body | JSON, with `Content-Type: application/json` |
| Asking for JSON | Every request sends `Accept: application/json`, and every `/api/...` URL also gets `?format=json` (or `&format=json`). **Whenever either one is present, the server must answer in JSON**, never HTML or plain text. |
| Auth | `Authorization: Bearer <token>` on everything except `/health` and `/api/auth/*` |
| Timeout | The game gives up after 15 s |
| Polling | While signed in, the game calls `GET /api/notifications` every 20 s, even while it's minimised to the tray |
| CORS | Not needed. The game is a desktop app, not a browser. |

### Response envelope

Success:
```json
{ "success": true, "data": ... }
```
Failure (any 4xx/5xx):
```json
{ "success": false, "error": "Human-readable message the game shows the player" }
```

How the game decides a call worked: **HTTP status < 400 AND (`success` is `true`, or the body has a `status` key)**. On failure it shows `error` (or `message`) to the player as-is, so keep those messages short and friendly.

On a **401** from any non-auth endpoint, the game deletes its saved token and asks the player to sign in again. So send 401 only for a missing, invalid or expired token, never for "not allowed to edit this task" (send 403 or 404 for that).

### Tokens

- Login and register return a `token`. The game stores only that token on the player's PC and never stores the password.
- A token should stay valid for a long time (30 days or more is recommended), because the game polls in the background for days.
- Tokens must be revocable: logging out on the web, or changing the password, should invalidate them.

---

## 2. Data shapes

### User (public)
```json
{
  "id": "uuid",
  "name": "Keval Patel",
  "username": "keval",
  "email": "someone@example.com",
  "timezone": "Asia/Kolkata",
  "created_at": "2026-12-19T12:30:00.000Z"
}
```
Never include the password or its hash.

### Task
```json
{
  "id": "uuid",
  "user_id": "uuid of the creator",
  "title": "Buy milk",
  "description": null,
  "due_at": "2026-12-19T12:30:00.000Z",
  "priority": "medium",
  "category": "personal",
  "is_completed": 0,
  "recurrence_rule": null,
  "assigned_to_user_id": "uuid or null",
  "assigned_by_user_id": "uuid or null",
  "assigner_name": "Alex",
  "assigner_username": "alex",
  "assignee_name": "Keval Patel",
  "assignee_username": "keval",
  "created_at": "2026-12-19T10:00:00.000Z",
  "updated_at": "2026-12-19T10:00:00.000Z"
}
```
- `due_at`: **UTC, ISO 8601, exactly `YYYY-MM-DDTHH:MM:SS.000Z`**, or `null` for no time. The game reads the first 19 characters, so don't send offsets like `+05:30`.
- `is_completed`: `0`/`1` or `true`/`false`. The game accepts either.
- `priority`: `low` | `medium` | `high` (default `medium`).
- `category`: `personal` | `work` | `study` | `health` | `other` (default `other`).
- The four `assigner_*` / `assignee_*` fields are joined from the users table. They are `null` when the task isn't assigned. The game shows "From @alex" and "To @sarah" with them.

### Notification
```json
{
  "id": "uuid",
  "user_id": "uuid of who receives it",
  "actor_id": "uuid of who caused it",
  "type": "task_assigned",
  "title": "📋 New Task Assigned",
  "body": "@alex assigned you: \"Buy milk\"",
  "data": "{\"taskId\":\"<task uuid>\",\"url\":\"/?view=tasks&taskId=<task uuid>\"}",
  "is_read": 0,
  "created_at": "2026-12-19T12:30:00.000Z"
}
```
- `data` can be a JSON **string** (as above) or an object. The game reads `taskId` from it either way.
- The game only reacts to `type: "task_assigned"`, but other types are fine and are ignored.

---

## 3. Endpoints

### Health
`GET /health` (no auth)
→ `200 {"status": "healthy", "service": "Synvy Backend API"}`

### Register
`POST /api/auth/register` (no auth)
```json
{ "name": "Keval Patel", "username": "keval", "email": "someone@example.com", "password": "…", "timezone": "Asia/Kolkata" }
```
- `username` is optional. If it's missing, use the part of the email before `@`, in lowercase. The game strips a leading `@`.
- `timezone` is the PC's zone name. It may be a Windows-style name. Store it as given, or fall back to `UTC`.
- `201 {"success": true, "data": {"token": "…", "user": {User}}}`
- `400` if name, email or password is missing. `409 "User already exists"` if the username or email is taken.

### Login
`POST /api/auth/login` (no auth)
```json
{ "email": "someone@example.com OR keval OR @keval", "password": "…" }
```
- **The `email` field can hold an email or a username**, with or without `@`. Match either one, case-insensitive.
- `200 {"success": true, "data": {"token": "…", "user": {User}}}`
- `401 "Invalid email or password"` (the same message for both cases).

### List tasks
`GET /api/tasks?filter=all&format=json`
- Returns every task where the caller is the **creator or the assignee**, **completed ones included** when `filter=all`. Without `filter=all`, return open tasks only.
- `200 {"success": true, "count": 3, "data": [Task, …]}`
- The game does its own sorting and filtering (today, to me, by me, done).

### Create task
`POST /api/tasks`
```json
{ "title": "Buy milk", "due_at": "2026-12-19T12:30:00.000Z", "priority": "medium", "category": "personal", "is_completed": false, "assigned_to_username": "alex" }
```
- `due_at` and `assigned_to_username` are optional. `assigned_to_username` has no `@`.
- If it's assigned: set `assigned_to_user_id`, set `assigned_by_user_id` to the caller, and **create a `task_assigned` notification for the assignee** (not when you assign a task to yourself).
- `201 {"success": true, "data": Task}`
- `400 "Title is required"`, `404 "No user called @alex"`.

### Assign an existing task
`POST /api/tasks/assign?format=json`
```json
{ "task": "<task id, or part of its title>", "to": "alex" }
```
- Look `task` up by id first, then by a case-insensitive title match among the caller's tasks.
- The caller must be the task's creator or its current assignee.
- Set the assignee and assigner, and send a `task_assigned` notification.
- `200 {"success": true, "message": "Assigned to @alex", "data": Task}`. The game shows `message`.
- `404 "Task not found"` / `404 "User not found"`.

### Update a task
`PATCH /api/tasks/<id>`
- `{"is_completed": true}` or `{"is_completed": false}` ticks it off or reopens it.
- `{"assigned_to_username": "alex"}` reassigns it and notifies the new assignee. `{"assigned_to_username": null}` or `""` unassigns it.
- Only the creator or the assignee may do this, otherwise `404`.
- `200 {"success": true, "data": Task}`

### Delete a task
`DELETE /api/tasks/<id>` → `200 {"success": true}` (creator or assignee only, otherwise `404`)

### Friends
- `GET /api/friends` → `200 {"success": true, "count": 2, "data": [User, …]}`
- `GET /api/friends/search?q=ale` → `200 {"success": true, "users": [User, …]}`. This is a case-insensitive match on username or name. Leave out the caller and return at most 10 users.
- `POST /api/friends/add` with `{"username": "alex"}` → `201 {"success": true, "data": User}`. Friendship goes both ways. Send `404 "User not found"` for an unknown user or for yourself.
- `DELETE /api/friends/<friend user id>` → `200 {"success": true}` (removes both directions).

### Notifications
- `GET /api/notifications?limit=20` → `200 {"success": true, "data": [Notification, …], "unreadCount": 1}`. Return the caller's own notifications only, **newest first**, at most `limit`.
- `POST /api/notifications/mark-read`:
  - `{"ids": ["uuid", …]}` marks those as read.
  - `{}` marks all of the caller's notifications as read.
  - It returns `200 {"success": true}`.
- The game marks a notification read as soon as it shows it, so the web app's unread badge stays in sync.

---

## 4. What the game does with it (for context)

- Synvy appears in the game as a character on a bench by the front door. Pressing E on her opens the Synvy panel: sign in or register, task lists, a new-task form, giving tasks to friends, and friends.
- Every 20 s the game checks notifications. A new `task_assigned` notification makes her wave and call it out, and it shows a Windows tray notification.
- Your open tasks with a due time become planner alarms in the game. Ticking one off in the game sends `PATCH is_completed: true`. Finishing or deleting a task on the web removes it from the game on the next refresh.

---

## 5. Security requirements

- Hash passwords with bcrypt or argon2. Never log passwords or tokens.
- Rate-limit `/api/auth/login` and `/api/auth/register` (for example 10 per minute per IP).
- Every task, friend and notification query must be scoped to the token's user, so one user can never read or change another user's data by guessing an id.
- HTTPS only (Vercel does this by default).
- Never put real secrets (database URL, JWT secret) in the client bundle or the repo. Use environment variables in Vercel.

---

## 6. Acceptance checklist

Run these against the deployed app, replacing `$URL` and `$T`. Each one must give the result shown.

```bash
URL=https://synvy.vercel.app
curl -s $URL/health -H 'Accept: application/json'                       # {"status":"healthy",...}

# register two users (or log in if they exist)
curl -s -X POST "$URL/api/auth/register?format=json" -H 'Content-Type: application/json' -H 'Accept: application/json' \
  -d '{"name":"Test A","username":"testa","email":"testa@example.com","password":"test-pass-123"}'
curl -s -X POST "$URL/api/auth/login?format=json" -H 'Content-Type: application/json' -H 'Accept: application/json' \
  -d '{"email":"@testa","password":"test-pass-123"}'                     # login by username works -> data.token
T=<token from above>
H=(-H 'Content-Type: application/json' -H 'Accept: application/json' -H "Authorization: Bearer $T")

curl -s -X POST "$URL/api/tasks?format=json" "${H[@]}" \
  -d '{"title":"Check game link","due_at":"2026-12-31T09:00:00.000Z","priority":"high","category":"work","assigned_to_username":"testb"}'
                                                                         # 201, assignee_username "testb"
curl -s "$URL/api/tasks?filter=all&format=json" "${H[@]}"                # includes it, with assigner/assignee names
curl -s "$URL/api/notifications?limit=20&format=json" "${H[@]}"          # (as testb) task_assigned, data has taskId
curl -s -X POST "$URL/api/notifications/mark-read?format=json" "${H[@]}" -d '{}'   # unreadCount -> 0 afterwards
curl -s -X PATCH "$URL/api/tasks/<id>?format=json" "${H[@]}" -d '{"is_completed":true}'
curl -s "$URL/api/tasks?format=json" -H 'Accept: application/json' -H 'Authorization: Bearer wrong'   # 401 JSON, not HTML
```

- [ ] Every response above is JSON, errors included.
- [ ] `due_at` comes back as `YYYY-MM-DDTHH:MM:SS.000Z` in UTC.
- [ ] A bad token gives 401. Editing someone else's task gives 404 or 403, never 401.
- [ ] Assigning a task creates exactly one `task_assigned` notification for the assignee.
- [ ] Login accepts an email, `username` or `@username` in the `email` field.
- [ ] No response contains a password or password hash.
