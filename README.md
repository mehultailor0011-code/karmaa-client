# Karmaa Client

The client portal login phase for Android, iOS, and web.

## Local configuration

Create a local `env.json` in the project root (it is ignored by Git):

```json
{
  "SUPABASE_URL": "https://your-project.supabase.co",
  "SUPABASE_ANON_KEY": "your-supabase-anon-key"
}
```

Use only the Supabase anon/publishable key; never put a service-role key in the
client app. Start the app with:

```sh
flutter run --dart-define-from-file=env.json
```

Login uses Supabase email/password authentication and then reads the signed-in
user's `client_users` row (`id`, `name`, and `status`). The row must have
`status = active`. Configure Supabase Row Level Security so clients can read
only their own row.

The home screen reads services and payments only from the `client_services`
and `client_payments` views. It expects the view columns described for this
phase; configure view access/RLS so each signed-in client sees only their own
rows. Payment receipts are not requested or displayed.

Approvals are read from the `client_approvals` view and comments from
`client_comments` (select only). Approval decisions and new comments are sent
only through `client_decide_approval` (`approved` or `changes_requested`) and
`client_add_comment` RPCs. The app does not create or alter database objects.
