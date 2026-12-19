# Google Play Data Safety worksheet

Use the exact Android release artifact, enabled Firebase project services, policy and SDK inventory when completing the Play Console form. These entries are a review worksheet.

| Candidate data type | Present in the current implementation | Purpose to verify |
| --- | --- | --- |
| Name, email address, user IDs | Firebase account, profile and invites | Account management and app functionality |
| Other financial information | User-entered bookkeeping balances and entries | App functionality and access controls |
| Business address, phone and email | Optional business profile fields | Workspace records and collaboration |
| Other user-generated content | Transaction titles, references, notes and reversal reasons | Bookkeeping and audit |
| Diagnostics, app interactions and device IDs | Review release SDK configuration and actual network behavior | Confirm before declaring |

Verify encryption in transit, collection and sharing choices, which fields are optional, and the role of each service provider. Document in-app deletion and a functional public deletion request page before submission. [Play Console Data Safety guidance](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) · [Google Play account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en)
