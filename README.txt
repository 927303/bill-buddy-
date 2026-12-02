BILL BUDDY V6 - FINAL FILES (all flat, upload every file to GitHub root)
1. config.js  -> paste SUPABASE_URL and SUPABASE_KEY (publishable key only)
2. Supabase SQL Editor -> run setup.sql (safe to run again)
3. Supabase Auth: Email ON, Site URL = https://www.billbuddy.website, email templates use {{ .Token }}
4. Vercel: framework "Other", empty build command
Admin tab shows only for official.billbuddy@gmail.com (checked on server).
