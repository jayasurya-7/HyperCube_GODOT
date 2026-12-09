# Connecting MOBBO to NeuroDash

How to add patient list, patient lock and data upload to the MOBBO training software using the
existing `sender.py` and `agent.py`.

## 1. What does what

| Piece | Job |
|---|---|
| NeuroDash server (`192.168.0.104:5000`) | Holds patients, locks and uploaded data |
| `sender.py` | Fetches the patient list, **uploads** CSVs and assessments |
| `agent.py` | Runs all day. Holds the **patient lock** and refreshes the list. **Never uploads** |
| MOBBO software | Calls both, writes the CSVs, reads `patients.json` |

You need both scripts. `agent.py` imports `sender.py`, so keep them in the same folder.

## 2. Install on the laptop

1. Install Python 3 and tick "Add to PATH". No extra packages are needed.
2. Copy `sender.py` and `agent.py` to one folder, for example `C:\NeuroDash\`.
3. Allow Python through Windows Firewall on private networks (the server sends UDP on port 5001).
4. On the server, make sure each patient is **active** and has **MOBBO** in their device list.

## 3. Fix the settings in `sender.py` first

`DEVICE_ID = "MOBBO"` is already right. These defaults are **not**:

| Setting | Current default | Change to |
|---|---|---|
| `UPLOAD_STATUS_FILE` | `C:\DeviceSetups\Mars\uploadStatus.txt` (the **MARS** one) | `C:\DeviceSetups\Mobbo\uploadStatus.txt` |
| `PATIENTS_FILE` | `C:\patients.json` | `C:\NeuroDash\patients.json` |
| `ASSESSMENT_ROOT` | `Documents\HomerPlutoData\fullassessment` | MOBBO's assessment folder |
| `SERVER_IP` / `SERVER_PORT` | `192.168.0.104` / `5000` | Your server, if different |

Edit `UPLOAD_STATUS_FILE` in the file. The others can be Windows environment variables:

```
setx NEURODASH_PATIENTS_FILE   C:\NeuroDash\patients.json
setx NEURODASH_ASSESSMENT_ROOT "C:\path\to\mobbo\fullassessment"
setx NEURODASH_SERVER_IP       192.168.0.104
setx NEURODASH_KEEPALIVE_SECONDS 30
```

Restart the agent and MOBBO after `setx`.

`NEURODASH_KEEPALIVE_SECONDS` matters: without it the agent only renews the lock when a trial ends,
so a long pause can let another laptop take the patient.

### `uploadStatus.txt`

The first comma-separated value is the current patient's base folder. The scripts then read:

```
<base>\data\sessions\sessions.csv
<base>\data\configdata.csv
```

**MOBBO must rewrite this file at every login** if each patient has a separate folder. Otherwise the
wrong patient's data is uploaded.

## 4. File formats the server requires

The server rejects files that do not identify the patient.

**`sessions.csv`** needs a `:User:` line before the column header:

```
:Location: ranipet
:Device: MOBBO
:User: AG10001
SessionNumber,DateTime,TrialNumberDay,...
```

Without it: `No ':User:' line found in sessions.csv`.

**`configdata.csv`** needs `HomerID` and `StartDate` columns. `StartDate` is `dd-MM-yyyy HH:mm:ss`,
set once at the patient's first login:

```
HomerID,StartDate,EndDate,...,TrainingSide,Location,Group
AG10001,03-10-2026 13:32:32,31-10-2026 23:59:59,...,Left,ranipet,Experimental
```

Without `HomerID` the upload is refused (`No HomerID found in configdata.csv`). Without `StartDate`
the upload succeeds but the dashboard shows an import error, so check the dashboard too.

`HomerID`, `:User:` and `user_id` in `patients.json` must be the same ID. Use only letters, digits,
`-` and `_`, up to 40 characters.

## 5. Start the agent automatically

Press `Win+R`, run `shell:startup`, and add a shortcut with this target:

```
pythonw C:\NeuroDash\agent.py
```

Check it: open `http://127.0.0.1:5055/status` in a browser.

## 6. What MOBBO has to call

| When | Call | Notes |
|---|---|---|
| Login screen opens, or Refresh pressed | `python sender.py --login` | Then re-read `patients.json` |
| Patient selected | `GET http://127.0.0.1:5055/start?patient=ID` | `409` = in use elsewhere: **do not log in** |
| Trial ends, after the CSV is saved | `GET .../trial-ended`, then `python sender.py --upload` | `"lost"` not null: stop the session |
| Assessment locked | `python sender.py --assessments` | |
| Logout and app exit | `GET .../stop` | |

If the server is unreachable, `/start` still returns OK. If the agent itself is not running, let the
patient log in anyway: a network fault must never stop therapy.

## 7. Patient list on the login screen

`patients.json` looks like this:

```json
{ "version": 16, "view": "4f2c3a574de8", "patients": [
  { "user_id": "AG10001", "side": "left", "status": "active", "devices": ["MOBBO", "MARS"] } ] }
```

- Show patients with `status` = `active` and `MOBBO` in `devices`.
- Show them as search suggestions that filter as the user types.
- A listed patient is already registered in NeuroDash, so **log in directly**. If there is no local
  folder yet, create it from `user_id` and `side`. Do not open a registration screen.
- The list has no name, age or location.

## 8. Code for a Unity (C#) MOBBO

This assumes MOBBO is a Unity project; the sample has not been compiled. For another framework, make
the same calls.

```csharp
using System;
using System.Collections;
using System.Diagnostics;
using System.IO;
using UnityEngine;
using UnityEngine.Networking;

public class NeuroDash : MonoBehaviour
{
    const string Agent = "http://127.0.0.1:5055";
    const string Folder = @"C:\NeuroDash";
    const string StatusFile = @"C:\DeviceSetups\Mobbo\uploadStatus.txt";

    // Call before StartSession so uploads read the right patient.
    public static void SetPatientFolder(string baseFolder)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(StatusFile));
        File.WriteAllText(StatusFile, baseFolder);
    }

    // done(false, message) only when another laptop holds the patient.
    public IEnumerator StartSession(string id, Action<bool, string> done)
    {
        using var req = UnityWebRequest.Get($"{Agent}/start?patient={UnityWebRequest.EscapeURL(id)}");
        req.timeout = 8;
        yield return req.SendWebRequest();
        if (req.responseCode == 409) done(false, req.downloadHandler.text);
        else done(true, "");
    }

    public IEnumerator TrialEnded()
    {
        Run("--upload");
        using var req = UnityWebRequest.Get($"{Agent}/trial-ended");
        yield return req.SendWebRequest();
        // If the reply's "lost" is not null, stop the session.
    }

    public IEnumerator StopSession()
    {
        using var req = UnityWebRequest.Get($"{Agent}/stop");
        yield return req.SendWebRequest();
    }

    // Runs sender.py without freezing the game, and logs what the server said.
    public static void Run(string mode)
    {
        var p = new Process();
        p.StartInfo = new ProcessStartInfo("python", $"\"{Folder}\\sender.py\" {mode}")
        {
            UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true
        };
        p.OutputDataReceived += (_, e) => { if (e.Data != null) UnityEngine.Debug.Log(e.Data); };
        p.Start();
        p.BeginOutputReadLine();
    }
}
```

## 9. Test before using with patients

1. `python sender.py --login` prints "Patients updated" or "up to date", and `patients.json` exists.
2. `http://127.0.0.1:5055/status` shows `"device": "MOBBO"`.
3. Log a patient in on one laptop, then on a second: the second is refused.
4. Finish a trial, then run `python sender.py --upload`. Both files must print **SUCCESS!**.
5. Check the patient's MOBBO data on the NeuroDash dashboard.

## 10. When data does not arrive

`sender.py --upload` **exits with code 0 even when the server refuses a file**. Read its output.

| Output | Cause |
|---|---|
| `No ':User:' line found` | `sessions.csv` header, section 4 |
| `No HomerID found` | `configdata.csv` column, section 4 |
| `File not found` | `uploadStatus.txt` points to the wrong folder |
| Nothing about CSV files at all | `uploadStatus.txt` is missing |
| `Server refused the connection` / `timed out` | Server not running, wrong IP, or other network |
| MARS data uploaded as MOBBO | `UPLOAD_STATUS_FILE` still points to the MARS folder |

## To confirm for MOBBO

- Where MOBBO saves `sessions.csv` and `configdata.csv`, and their columns.
- Where it saves assessments. They are sent only as `<root>\<patient>\<left|right|both>\<A0>\` with an
  `A0.locked` file marking the timepoint finished.
- That the server accepts MOBBO's session columns and shows them correctly.
