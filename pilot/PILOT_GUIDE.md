# OneAI Pilot Evaluation Guide
## For Cooperative Bank Evaluators

---

## What You're Evaluating

OneAI is an AI platform purpose-built for cooperative banks. It gives your staff an AI assistant that has real-time access to your core banking system, customer data, compliance rules, and transaction history — and can reason across all of it in seconds.

**Three AI agents are available in this pilot:**

| Agent | What it does | Who uses it |
|---|---|---|
| **RM AI** | Customer lookups, loan eligibility, collections support | Relationship Managers, Branch Staff |
| **Compliance AI** | AML scanning, PEP checks, automatic STR drafting | Compliance Officers, CO |
| **Fraud AI** | Real-time fraud scoring, velocity anomaly detection, case creation | Risk Officers, Branch Managers |

---

## Before You Start

### The Interactive Demo (No Installation Needed)

Open this URL in any browser — share it with your MD, Chairman, or Board:

```
http://YOUR-SERVER-IP/demo/oneai-demo.html
```

Or open the file `pilot/oneai-demo.html` directly in Chrome/Edge. It works fully offline with synthetic data. Personalise it by entering your bank's name in the onboarding wizard.

### The Full System (Live AI)

Access the full deployment at `http://YOUR-SERVER-IP` after running `deploy.sh`. This connects to real Claude AI (Anthropic) and your configured test data.

Default login: `admin@yourbank.in` / `[password from deploy.sh output]`

---

## Evaluation Scenario 1: Loan Processing Speed

**The problem today:** A customer walks in for a ₹5 lakh business loan. Your RM spends 45-90 minutes checking CBS, calculating FOIR, reviewing past EMI records, checking PEP lists, and typing the appraisal note. Sanction takes 3-7 days.

**With OneAI (demonstrate in 4 minutes):**

1. Log in as Branch Manager → Click **RM AI** in sidebar
2. The scenario is pre-loaded: Rajesh Mehta wants a ₹5L business loan
3. Click the "Loan Eligibility Assessment" scenario card
4. Watch RM AI:
   - Pull the customer profile from CBS in real time
   - Check all 3 account types simultaneously
   - Calculate FOIR, LTV, and credit risk
   - Generate a recommendation with exact terms
5. Total time: **under 90 seconds**

**Questions to ask your team:**
- How long does this process take manually today?
- How many loan applications does each RM handle per day?
- What percentage are declined at verification (wasted effort)?

**ROI Estimate:** If your bank processes 50 loans/month and RM time drops from 2 hours to 15 minutes per loan, that's **72.5 man-hours/month recovered** — worth ₹58,000+ in staff cost.

---

## Evaluation Scenario 2: AML Compliance & STR Filing

**The problem today:** Your compliance officer manually reviews flagged transactions, cross-checks PEP lists, calculates AML risk scores, and types STRs into the FIU-IND portal. Each case takes 2-4 hours. Backlogs build up. RBI deadline pressure is constant.

**With OneAI (demonstrate in 5 minutes):**

1. Click **Compliance AI** in sidebar
2. The scenario: Priya Ventures deposits ₹9.8L in 4 tranches of ₹2.45L each
3. Click the "Sub-threshold Cash Structuring" scenario card
4. Watch Compliance AI:
   - Detect structuring pattern (4 × ₹2.45L = ₹9.8L, just below ₹10L CTR threshold)
   - Run PEP check against UN/OFAC/RBI lists — finds a political nexus
   - Calculate AML risk score: 87/100 (CRITICAL)
   - Draft the STR automatically, citing PMLA 2002 sections
5. The officer reviews and submits — total time: **12 minutes instead of 3 hours**

**Questions to ask your compliance team:**
- How many STRs do you file per month currently?
- What percentage of AML alerts are false positives today?
- How many hours does your CO spend on manual screening?

**RBI Compliance Value:** OneAI maintains a full audit trail for every decision, with timestamps, rule citations, and approver records — exactly what RBI inspectors look for.

---

## Evaluation Scenario 3: Fraud Detection & Response

**The problem today:** Your fraud detection is reactive — you find out after the money is gone. Manual transaction reviews happen the next morning. By then, ₹14+ lakhs may have left the bank.

**With OneAI (demonstrate in 5 minutes):**

1. Click **Fraud AI** in sidebar
2. See the live fraud dashboard — 3 active alerts, ₹14.7L at risk
3. Click **"Run Fraud AI Analysis"** on the critical alert (Account ACC005001)
4. Watch Fraud AI:
   - Detect 5 transactions × ₹99K in 30 minutes (just below ₹1L IMPS limit)
   - Run graph analysis — finds 3 connected accounts with the same mobile number
   - Expose a mule account network — total exposure ₹18.7L across 4 accounts
   - Recommend: freeze all 4 accounts + file cybercrime complaint + draft STR
5. Total detection and response time: **under 4 minutes** instead of next morning

**Questions to ask your risk team:**
- What is your current fraud loss per year?
- How many fraud cases are detected in real time vs. post-facto?
- What is your false positive rate on current fraud rules?

**Protection Value:** If OneAI prevents even one ₹10L fraud per quarter, the annual protection value exceeds the platform cost 5×.

---

## Technical Evaluation Checklist

For your IT team to complete:

### Infrastructure
- [ ] API responds at `/health` endpoint
- [ ] All 5 services start cleanly (`docker compose ps`)
- [ ] Database migrations run without errors
- [ ] Redis cache is functional (session management works)

### Security
- [ ] JWT tokens expire correctly (test with invalid/expired token)
- [ ] Multi-tenancy is enforced (user from Bank A cannot see Bank B data)
- [ ] All API endpoints require authentication
- [ ] Audit log records every agent action
- [ ] PEM keys are stored outside application containers

### Performance
- [ ] Agent response time < 30 seconds for standard queries
- [ ] API handles 10 concurrent users without degradation
- [ ] Database queries use RLS (Row Level Security) correctly

### Compliance
- [ ] Audit trail captures: who, what, when, outcome for every AI decision
- [ ] AML scan references PMLA 2002 and RBI Master Directions correctly
- [ ] PEP check runs against UN Consolidated List (can be verified)
- [ ] STR draft cites correct FIU-IND reporting format

### Data Sovereignty
- [ ] All data stays on your server — nothing leaves your infrastructure
- [ ] Only the text of queries goes to Anthropic (no customer PII in prompts)
- [ ] Confirm: CBS/core banking data never leaves your network

---

## Questions We Expect from Your Board

**Q: Is customer data sent to Anthropic (Claude AI)?**
A: No. OneAI sends only anonymised query text to Claude. Customer names, account numbers, and financial data are retrieved from your CBS after the AI decides what to look up — they never appear in the AI prompt. Full data flow diagram available on request.

**Q: What happens if the AI gives wrong advice?**
A: The AI always provides a recommendation, not a decision. Every suggestion requires human approval from your staff. The AI is a research assistant — your officer has final authority. All decisions are logged with the approver's name.

**Q: Can this connect to our CBS (core banking system)?**
A: Yes. OneAI has a CBS connector layer that works with Finacle, BankMate, Flex Cube, and custom CBS systems. A 2-week integration project with your CBS vendor is typically required. We provide the API specs and assist throughout.

**Q: What does RBI say about AI in banking?**
A: RBI's guidelines on outsourcing (2023) and AI/ML in credit (Master Directions 2024) require: human oversight of AI decisions, full audit trail, no sole reliance on AI for credit decisions, and data localisation. OneAI is designed to meet all these requirements.

**Q: What is the cost?**
A: Pilot deployment is free for 30 days. Production pricing is ₹X per branch per month (contact pilots@oneai.in). The Anthropic API usage cost for a 5-branch bank running all 3 agents is approximately ₹12,000-18,000/month.

---

## Evaluation Timeline

| Week | Activity |
|---|---|
| **Week 1** | Deploy + configure with your bank's name and test data |
| **Week 2** | Staff walkthrough — RMs, compliance officer, risk team |
| **Week 3** | Parallel run — real transactions through OneAI in read-only mode |
| **Week 4** | Evaluation report + go/no-go decision |

---

## What Comes Next (Production Deployment)

If you decide to proceed:

1. **CBS Integration** (2 weeks) — Connect to your core banking system for live data
2. **Data Migration** (1 week) — Import historical customer and transaction data
3. **Staff Training** (3 days) — Train RMs, compliance officers, and branch managers
4. **Parallel Run** (2 weeks) — Run alongside existing systems, verify accuracy
5. **Go Live** — Phased rollout starting with 1-2 branches

**Full production SLA:** 99.5% uptime, < 30s P95 response time, 24×7 support during banking hours.

---

## Contact

**Pilot Support:** pilots@oneai.in | +91-XXXXXXXXXX
**Technical Issues:** tech@oneai.in
**Request Full Deployment:** https://oneai.in/pilot

---

*OneAI is built on Anthropic's Claude, the only frontier AI model with Constitutional AI safety guarantees. All data stays on your infrastructure.*
