# P3 — Student Walkthrough (Azure: Cognito created by hand)

You add login and user management to the app. Entra ID is not available in the TUCN tenant, so you use **Amazon Cognito** (AWS, free tier: 10,000 users). Your apps stay on Azure. You create the Cognito user pool by hand in the AWS console, then give three public values to the Azure apps. About 60 minutes.

**Prerequisite:** P1 and P2 work (apps deployed, gold files in storage). You need an AWS account: use the [AWS account setup](https://github.com/agi1clj/CC2026_DS_Infra_AWS/blob/main/docs/p1/aws-account-setup.md) (Free plan, no credit card charges for this lab). The screenshots use region `eu-central-1`; any region works.

> AWS track? Use the [AWS P3 walkthrough](https://github.com/agi1clj/CC2026_DS_Infra_AWS/blob/main/docs/p3/student-walkthrough.md): Terraform builds the same pool for you. The code you write in the Apps repo is the same on both tracks.

## What is provided and what you build

| Part | Who |
|---|---|
| Terraform variables `cognito_issuer`, `cognito_client_id`, `cognito_domain`: they reach both Azure apps as environment variables | **Provided** |
| The Cognito user pool, the group, the two users, the app client (this guide, by hand in the console) | **You build it** |
| Login in the frontend, JWT check and device filter in the backend, `/api/profile` | **You build it** (Apps repo, `docs/p3/challenge.md`) |

## How it works

Terms: **IdP** (identity provider) signs users in. **OIDC** is the login protocol on top of OAuth 2. **JWT** is a signed token with **claims** (facts about the user). **PKCE** protects the login of a browser app that has no secret.

```text
browser --1 redirect--> Cognito login page
browser <--2 code------ Cognito
browser --3 code + PKCE--> Cognito --> ID token (JWT)
browser --4 Authorization: Bearer <ID token>--> Azure backend
backend --5 public keys (JWKS)--> Cognito: checks signature, issuer, audience, expiry
backend --6 reads claims--> admin: all devices, user: the device from the claim
```

| User | Group | `custom:deviceId` | Sees |
|---|---|---|---|
| `admin@test.com` | `admin` | none | all devices |
| `test@test.com` | none | `device-001` | only `device-001` |

## 1. Get the P3 code

In your Infra repo, on `main`:

```bash
cd CC2026_<LastName>_<FirstName>_Infra
git checkout main
gh pr diff 2 --repo agi1clj/CC2026_DS_Infra | git apply
git add -A && git commit -m "feat(p3): pass Cognito settings to the apps" && git push
```

`git apply` reports an error? You changed a file that the PR also changes. Nothing was applied. Ask the instructor.

## 2. Create the user pool (console wizard)

Open the AWS console, region of your choice, **Amazon Cognito → Get started** (or **User pools → Create user pool**).

![Define your application](img/01-define-application.png)

1. **Application type:** *Single-page application (SPA)*. This gives a public client with no secret.
2. **Name your application:** `cc2026-p3-spa`.

![Configure options](img/02-configure-options.png)

3. **Options for sign-in identifiers:** tick **Email** only.
4. **Self-registration:** **untick** *Enable self-registration*. Only you create users.
5. **Return URL:** your frontend URL from P1 with `/` at the end, for example `https://<frontend>.<env-domain>.azurecontainerapps.io/`. Find it with `terraform -chdir=terraform/environments/dev output frontend_url` or in the P1 deployment summary.
6. **Create user directory.**

> These sign-in options cannot be changed later. If you got them wrong, delete the pool and start again.

The wizard creates the user pool, the app client and a login domain for you.

## 3. Copy the pool ID

**User pools →** your pool → **Overview**.

![Pool overview](img/03-pool-overview.png)

Copy the **User pool ID** (for example `eu-central-1_AbCdEfGhI`). The **issuer** is:

```text
https://cognito-idp.<region>.amazonaws.com/<user pool ID>
```

Open `<issuer>/.well-known/openid-configuration` in the browser. It must show JSON. The backend gets the signing keys from the `jwks_uri` in this document.

## 4. Add the custom attribute `deviceId`

**Authentication → Sign-up → Custom attributes → Add custom attributes.**

![Custom attribute](img/04-custom-attribute.png)

Name: `deviceId`, type **String**, **Mutable** ticked. **Save changes.** Cognito stores it as `custom:deviceId`. You cannot rename or delete a custom attribute later.

## 5. Create the group `admin`

**User management → Groups → Create group.**

![Create group](img/05-create-group.png)

Group name `admin` (exactly, lower case). Description as you like. No IAM role. **Create group.**

## 6. Create the two users

**User management → Users → Create user.**

![Create user](img/06-create-user.png)

For each user:

1. **Invitation message:** *Don't send an invitation*.
2. **Email address:** `admin@test.com`, then `test@test.com`. Tick **Mark email address as verified**.
3. **Temporary password:** *Set a password*. Choose 8 or more characters with upper case, lower case, a digit and a symbol. Write it down.
4. **Create user.**

The status of both users is **Force change password**. At the first login, Cognito asks for a new password. That is normal.

### 6.1 Give `test@test.com` a device

Open the user `test@test.com` → **Edit** (user attributes) → **Add attribute**.

![Choose the attribute](img/07-user-attribute.png)

Choose `custom:deviceId`, value `device-001`, **Save changes**.

![User details](img/08-user-details.png)

The user now has the attribute `custom:deviceId = device-001`.

### 6.2 Put `admin@test.com` in the group

Open `admin@test.com` → **Group memberships → Add user to group**.

![Add user to group](img/09-add-to-group.png)

Select `admin` → **Add**. The admin has no `deviceId`.

## 7. Check the app client

**Applications → App clients →** `cc2026-p3-spa`.

![App client](img/10-app-client.png)

Copy the **Client ID**. **Client secret** must be empty (`-`): a browser app cannot keep a secret.

Open the tab **Login pages → Edit** (Managed login pages configuration).

![Callback and sign-out URLs](img/11-callback-urls.png)

1. **Allowed callback URLs:** your frontend URL with `/` at the end. Click **Add another URL** and add `http://localhost:3000/` for local tests.
2. **Allowed sign-out URLs:** **Add sign-out URL** and enter the same two URLs. Without this, sign-out fails with an error page.
3. **OpenID Connect scopes:** keep `openid` and `email`. You can remove `phone`.
4. **Save changes.**

The URL must match exactly what the frontend sends (`https`, same host, trailing `/`).

## 8. Open the login page

On the same tab click **View login page** (the new tab shows the login form).

![Login page](img/12-login-page.png)

The address starts with your domain, for example `https://eu-central-1xxxxxxxxx.auth.eu-central-1.amazoncognito.com/login?...`. The **domain** value is everything before `/login`:

```text
https://<prefix>.auth.<region>.amazoncognito.com
```

You now have the three values:

| Value | Example |
|---|---|
| `COGNITO_ISSUER` | `https://cognito-idp.eu-central-1.amazonaws.com/eu-central-1_AbCdEfGhI` |
| `COGNITO_CLIENT_ID` | `1abc23def4ghi5jkl6mno7pqr` |
| `COGNITO_DOMAIN` | `https://eu-central-1xxxxxxxxx.auth.eu-central-1.amazoncognito.com` |

They are public values, not secrets. The passwords of the users are secrets: keep them out of the repository.

## 9. Give the values to the Azure apps

Store them as GitHub variables, then start a manual run of the `terraform` workflow with **Apply** ticked:

```bash
gh variable set COGNITO_ISSUER --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra --body "<issuer>"
gh variable set COGNITO_CLIENT_ID --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra --body "<client id>"
gh variable set COGNITO_DOMAIN --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra --body "<domain>"
gh workflow run terraform --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra
gh run watch --repo <github-user>/CC2026_<LastName>_<FirstName>_Infra
```

Terraform adds `COGNITO_ISSUER`, `COGNITO_CLIENT_ID` and `COGNITO_DOMAIN` to the backend and the frontend. Both apps restart.

## 10. Build the Apps part

In your Apps repo, on `main`:

```bash
git checkout main
gh pr diff 2 --repo agi1clj/CC2026_DS_Applications | git apply
git add -A && git commit -m "feat(p3): add the challenge brief"
```

Open `docs/p3/challenge.md` and implement the backend and the frontend. Push to `main`: your deploy workflow publishes the new images. For local tests, put the three values in `.env` and run `docker compose up --build`.

## 11. Test the flows

| Flow | Expected |
|---|---|
| Open the app, not signed in | Sign-in button, no data |
| Sign in as `admin@test.com` (set a new password at the first login) | Role `admin`, data of all devices |
| Sign out, sign in as `test@test.com` | Role `user`, device `device-001`, only its data |
| `curl <backend url>/api/data` | 401 |
| `curl -H "Authorization: Bearer <user token>" "<backend url>/api/data?device_id=device-002"` | 403 |

## 12. Logs

The backend writes a WARNING line for every failed check (wrong audience, expired token, no device claim). Read them in the Azure portal: **your backend container app → Monitoring → Log stream**, or **Logs** with a query such as `ContainerAppConsoleLogs_CL | where Log_s contains "auth failed"`. For App Service hosting: **Monitoring → Log stream**.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `redirect_mismatch` at the login page | The frontend URL is not in **Allowed callback URLs**. Check `https`, the host and the trailing `/` |
| Sign-out shows an error page | Add the URL in **Allowed sign-out URLs** (step 7) |
| Login works, API gives 401 | Wrong `COGNITO_CLIENT_ID` (audience), or the frontend sent the access token. Send the **ID token** |
| API gives 503 `Authentication is not configured` | The backend has no `COGNITO_*` variables. Check step 9 and wait for the restart |
| User gets 403 on everything | The user has no `custom:deviceId` (step 6.1) |
| "Force change password" loops | Use a new password with upper case, lower case, a digit and a symbol, 8 or more characters |

## Clean up

When the course ends: **User pools →** your pool **→ Delete user pool**. Tick **Deactivate deletion protection** and **Delete Cognito domain**, then enter the pool name. The pool is free while you keep it, so you can leave it until the final evaluation.

## Bonus (+1 p)

Create the same pool with Terraform (`aws_cognito_user_pool`, `aws_cognito_user_pool_client`, `aws_cognito_user_group`, `aws_cognito_user`). The [AWS repo](https://github.com/agi1clj/CC2026_DS_Infra_AWS/tree/main/terraform/modules/cognito) has a finished module to read.
