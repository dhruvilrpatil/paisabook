# Sharing a book

- [How to share a book](#how-to-share-a-book) in the app
- [Try it on this computer](#try-it-on-this-computer) now
- [Set it up for real phones](#set-it-up-for-real-phones) once, about 30 minutes
- [Put the website online](#put-the-website-online) with the same data

## How to share a book

Everybody needs PaisaBook and an account of their own.

**The owner**

1. On “Your books” press “New book”. Give it a name, choose **Group**, and press “Create
   book”. A personal book can never be shared, and cannot become a group later.
2. Open the book and press “Menu”, then “Invite someone”.
3. Choose how long the code works, and press “Create code”.
4. Press the sign beside the code to copy it, and send it to the other person.

**The other person**

5. On “Your books” press “Join a book”, enter the code, and press “Join”. The book appears in
   their list.

**The owner again**

6. Everybody who joins can only look at first. To let them add entries, press “Menu”, “Manage
   book”, “Members”, the three dots beside the person, and “Make editor”.

Members see each other's username, picture and role. The username is the email address until
somebody changes it under “Your account”. Only the owner changes roles.

### Who may do what

| | Owner | Editor | Viewer |
|---|---|---|---|
| See entries, sums, photos and places | yes | yes | yes |
| Add, change and delete entries | yes | yes | no |
| Invite, change members, rename, archive | yes | no | no |

### Good to know

- What one person saves reaches the others by itself, as soon as both have a connection.
  Without one it is kept on the phone, marked, and sent later.
- Anybody who has the code can join until it ends. “Replace code” and “Turn off this code”
  stop it at once. Whoever has joined stays.
- After a wrong code the next try has to wait a minute.
- “Suspend” takes the book away from a member. Their entries stay, and a code does not let them
  back in. “Restore as viewer” does.
- When two people change the same entry, the later change counts. The earlier one stays in the
  history of the entry and can be used again.

## Try it on this computer

The version on this computer talks to a test server that also runs on this computer. It is
enough to see how sharing works.

1. Open http://localhost:8090. Press “Continue with Google” and choose “Asha Patil”.
2. Open http://127.0.0.1:8090 in a second tab, and choose “Ravi Shah”. It is the same app, but
   the browser remembers another person there.
3. Share a book as described above. Then add an entry in one tab and look at the other.

These are made-up people. “Demo” has three example books. Everything made there is gone when
the test server stops.

## Set it up for real phones

Two phones can only share a book through a server on the internet. PaisaBook is made for
Google's Firebase. Its free quota is 50,000 reads and 20,000 changes a day, and 1 GB, without a
credit card. That is plenty for a family. Mind large books: opening one after a break of more
than half an hour reads all its entries again, so a book with 2,000 entries can be opened
about 25 times a day by all members together.

Nothing of this has been done yet. It needs your own Google account, so only you can do it.
The names in the console are as of December 2026.

1. **Project.** Open https://console.firebase.google.com and create a project. Google
   Analytics is not needed.
2. **Signing in.** Open “Security”, “Authentication”, and the tab “Sign-in method”. Switch on
   “Google” and “Email/Password”, and save each.
3. **Database.** Open “Databases & Storage”, “Firestore”, and press “Create database”. Take the
   Standard edition if it asks. As the location choose **asia-south1 (Mumbai)**, which cannot be
   changed later. Start in **production mode**.
4. **App.** On the overview of the project press “Add app” and choose Android.
   - Package name: `app.paisabook.paisabook`
   - Then open “Settings”, “General”, “Your apps”, and add this SHA-1 under “SHA certificate
     fingerprints”. Google only lets in apps that are signed with a known key.

     `C4:39:29:E3:98:79:34:C8:B0:45:49:13:18:2E:B8:23:F9:BB:77:5F`

     This is the test key of the first development computer. Another computer has another one:
     `keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -storepass android`
   - Download `google-services.json` **after** that. Keep it out of Git and do not post it.
5. **Rules.** They decide who may see and change what. In PowerShell, in the folder of
   PaisaBook, with the ID of your project instead of `YOUR-PROJECT-ID`:

   ```powershell
   npx firebase login
   ```

   ```powershell
   npx firebase deploy --only firestore --project YOUR-PROJECT-ID
   ```

   Do this again whenever `firestore.rules` changes, and before you hand out a newer app.
6. **App for phones.** This reads the four values it needs from the file of step 4:

   ```powershell
   powershell -ExecutionPolicy Bypass -File tool\phone_build.ps1 "$env:USERPROFILE\Downloads\google-services.json"
   ```

7. **Install.** Send `build\app\outputs\flutter-apk\app-profile.apk` to each phone and open it
   there. Android asks once whether it may install apps from that source.
8. Sign in on two phones with different accounts, and share a book as described above.

### When the email to verify an address does not arrive
1. The app says whether it could be sent. “Too many attempts”: wait an hour.
2. Look in the spam folder for `noreply@<project>.firebaseapp.com`. Company mail often blocks it.
3. In the Firebase console, open “Authentication”, “Sign-in method”: “Email/Password” is on.
4. Open “Authentication”, “Templates”: set the sender name, for example “PaisaBook”.
5. For an address of your own, enter your mail account under “SMTP settings” there, or add your
   domain to the template. This is what makes such emails arrive at companies.

## Put the website online

Whoever signs in on the website with the same account sees the same as on the phone: books,
entries, members, own categories and limits. It uses the same Firebase project, so do the steps
above first.

1. Tell Firebase about the website, once. For `paisabook-ubrivant` this is done:

   ```powershell
   npx firebase apps:create WEB PaisaBook --project YOUR-PROJECT-ID
   ```

2. Build it. This fetches its settings from Firebase, and puts everything into `release\web`:

   ```powershell
   powershell -ExecutionPolicy Bypass -File tool\web_build.ps1 YOUR-PROJECT-ID
   ```

### On Vercel

No GitHub is needed. `release\web` is complete, with the settings for Vercel in `vercel.json`.

1. Open <https://vercel.com/drop> and sign in.
2. Drag the folder `release\web` onto the page.
3. Enter a name for the project, for example `paisabook`, and press “Deploy”.
4. Copy the address it shows, such as `paisabook.vercel.app`.
5. Tell Firebase that this address may sign people in: in the
   [Firebase console](https://console.firebase.google.com/) open the project, “Authentication”,
   “Settings”, “Authorized domains”, press “Add domain” and enter the address without `https://`.
   Until then Google refuses to sign in there.
6. Open the address in a private window. If Vercel wants visitors to log in, open the project
   there, “Settings”, “Deployment Protection”, and switch “Vercel Authentication” off.

For a newer version, build it again and drop the folder onto the same project in the dashboard of
Vercel. The address stays.

The free plan of Vercel (Hobby) is only for personal, non-commercial use.

### On Firebase

```powershell
npx firebase deploy --only hosting --project YOUR-PROJECT-ID
```

It is then at `https://YOUR-PROJECT-ID.web.app`, which Firebase knows already. For an address of
your own, open “Hosting” in the console and press “Add custom domain”.

### Good to know about the website

A browser keeps no books. They are read again with every visit, which counts towards the quota
above, and changes made without a connection are lost when the page is closed. The browser asks
before that. On a computer that others use, press “Sign out”.

## Delete an account

“Your account”, “Delete account and erase data”. The page lists what goes. It cannot be undone:

- The books of that person disappear for all their members.
- Entries they added to books of others stay, without their name, so that the sums stay right.
- With the same Google account or email somebody can start again, with nothing.

### Not included

- **Play Store.** This is a version for testing among people you know. The store needs a key of
  your own, a privacy policy and more, which is Milestone 6 of the plan. Leave “App Check”
  unenforced in the console until then, because it only trusts apps from the store.
- **iPhone.** Needs a Mac with Xcode, an Apple developer account, and “Sign in with Apple” beside
  Google.
