# SECURITY — the credential incident, and the release checklist

## The problem

A **live GBIF account password** and the associated email address were written
in plaintext into two scripts, and those scripts are tracked in this
repository:

| File | Line | Variable |
|---|---|---|
| `Code/GBIF_species_list.R` | 12 | `pwd` |
| `Code/GBIF_occ_download.R` | 6 | `pwd` |

They were present in the original Dropbox `Code/` folder and so came through
into commit `b708007`, the unmodified import. The repository has a remote
configured:

```
https://github.com/vernonvisser/TES_NbS_NbS.git
```

Treat the password as compromised. Deleting the lines does not help on its own:
once a value is in a commit it stays in the history, and if the repository has
been pushed it is on GitHub's servers and may have been scraped. GitHub's
own secret-scanning picks up credentials in public repositories within minutes.

---

## What to do, in order

### 1. Rotate the password. Now, before anything else.

Sign in at [gbif.org](https://www.gbif.org/) and change the account password.
Nothing below matters if this is not done first — history scrubbing reduces
future exposure, it does not undo past exposure.

While there, check the account's download history for anything you did not
request.

### 2. Establish whether it was pushed

```bash
git ls-remote origin                 # does the remote exist and have refs?
git log origin/main..main --oneline  # commits you have that the remote does not
git log main..origin/main --oneline  # the reverse
```

If `git ls-remote` returns nothing, the repository was never created or pushed
and only steps 1, 3 and 4 apply. If it returns refs, assume exposure and do
step 5 as well.

Also check whether the repository is public:

```bash
gh repo view vernonvisser/TES_NbS_NbS --json visibility,isPrivate
```

If it is public and you are not ready to publish, make it private now. That
does not un-expose the password, but it stops further scraping.

### 3. Fix the scripts

Replace the hard-coded values with environment variables. In both files:

```r
# before
user  = "vervis"
pwd   = "..."
email = "..."

# after
user  <- Sys.getenv("GBIF_USER")
pwd   <- Sys.getenv("GBIF_PWD")
email <- Sys.getenv("GBIF_EMAIL")
stopifnot(nzchar(user), nzchar(pwd), nzchar(email))
```

Put the real values in `.Renviron` at the repository root. It is gitignored.
`.Renviron.example` is the tracked template:

```
GBIF_USER=yourusername
GBIF_PWD=yourpassword
GBIF_EMAIL=you@example.com
```

R reads `.Renviron` automatically at startup. Restart the R session after
editing it.

### 4. Stop it happening again

`.gitignore` already covers `.Renviron`. Add a pre-commit check as well:

```bash
pip install detect-secrets   # or: pipx install detect-secrets
detect-secrets scan > .secrets.baseline
```

and, as a crude but effective guard, before any commit:

```bash
git diff --cached | grep -niE '(pwd|password|api[_-]?key|token|secret)\s*(=|<-)\s*"'
```

### 5. Scrub the history

Only after steps 1 and 3. Two routes.

**Route A — rewrite history, keep it (`git-filter-repo`, recommended).**
Preserves commit `b708007` and the provenance chain.

```bash
pip install git-filter-repo

# from a FRESH clone — filter-repo refuses to run on a repo with a remote
git clone https://github.com/vernonvisser/TES_NbS_NbS.git scrub
cd scrub

# put the old password in a replacements file, one per line:
#   literal:THEOLDPASSWORD==>REDACTED
printf 'literal:%s==>REDACTED\n' 'THE_OLD_PASSWORD' > ../replace.txt

git filter-repo --replace-text ../replace.txt

git remote add origin https://github.com/vernonvisser/TES_NbS_NbS.git
git push --force --all
git push --force --tags
```

Then delete `../replace.txt` — it contains the password.

**Route B — start the remote over.** Simpler, and reasonable here because the
repository is two days old and has few commits. You lose nothing but the
remote's history.

```bash
gh repo delete vernonvisser/TES_NbS_NbS          # or delete it in the web UI
# locally: scrub as in Route A, or re-init from the cleaned working tree
gh repo create vernonvisser/TES_NbS_NbS --private --source=. --push
```

**After either route:** anyone who cloned or forked must delete their copy and
re-clone. A rewritten history does not propagate; an old clone still holds the
password and will try to push it back. GitHub also keeps unreferenced commits
reachable by SHA for a period — if the repository was public, open a support
request asking them to purge the cached views, or use Route B.

---

## Release checklist

Plan §8 #10 and §10 step 13 call for a clean, runnable repository and a Zenodo
DOI at submission. Work through this before making the repository public.

**Credentials and privacy**

- [ ] GBIF password rotated
- [ ] Hard-coded credentials removed from all tracked files
- [ ] History scrubbed, or the remote recreated
- [ ] `.Renviron` gitignored and not present in any commit
- [ ] `Code/Admin/` confirmed absent from the repository and from history —
      it holds grant applications, CVs and signed MOUs
      (`git log --all --name-only -- '*Admin/*'` should be empty)
- [ ] No personal email addresses in tracked scripts beyond the corresponding
      author's
- [ ] `sdms.qsub` contains a notification email address — decide whether it
      stays

**Repository hygiene** (full list at the end of `CODEMAP.md`)

- [ ] Dead scripts moved to `Code/Deprecated/` or removed
- [ ] `conflicted copy` files gone
- [ ] Leftover code from other projects stripped from `Measures_of_change.R`
- [ ] One canonical `Measures_of_change` script, not two
- [ ] Every live script runs from a fresh clone with the junctions recreated

**Reproducibility**

- [ ] `README.md` setup instructions verified on a clean machine
- [ ] R version and key package versions recorded (consider `renv::snapshot()`)
- [ ] `docs/CODEMAP.md` lists every script, with its status
- [ ] A species flow diagram (29,099 → cleaned → >20 occ → modelled 4,351 →
      AUC-passed 4,030 → assigned to NbS types), per plan §8 #1

**Deposit**

- [ ] Large outputs that belong with the paper identified for the Zenodo
      deposit — `Table_species_information.csv`, `Summary_AUC_Boyce.csv`, the
      per-species results table. These are too big for git and live in Dropbox.
- [ ] `CITATION.cff` added
- [ ] Licence chosen and added (CC-BY-4.0 for data, MIT or GPL-3 for code is
      the usual pairing in this field)
- [ ] Zenodo–GitHub integration enabled, repository released, DOI minted
- [ ] DOI cited in the manuscript's data-availability statement
