#!/bin/bash

# --- CONFIGURAZIONE ---
PROJECT_KEY="kernel_panic"
SONAR_URL="http://host.docker.internal:9000"
SONAR_TOKEN="sqp_1335338ff08af4ce66bc7c2675d5a1d1034bcc61"
TEMP_JSON="gdlint-sonar.json"
TEMP_RAW="gdlint_raw.tmp"

echo "🚀 Avvio pipeline di analisi..."

# 1. Esecuzione gdlint salvando su file temporaneo (più sicuro della pipe diretta)
echo "1. Esecuzione gdlint..."
gdlint . > "$TEMP_RAW" 2>&1

# 2. Conversione via Python leggendo dal file appena creato
echo "2. Elaborazione dati..."
python3 - <<EOF
import json, re, os

issues = []
rules = []
rule_ids = set()
# Questa regex ignora "./" iniziale se presente
pattern = re.compile(r'^(?:\./)?(.*?):(\d+): Error: (.*) \((.*)\)')

if os.path.exists('$TEMP_RAW'):
    with open('$TEMP_RAW', 'r') as f:
        lines = f.readlines()
        print(f"DEBUG: Righe lette dal file raw: {len(lines)}")
        for line in lines:
            match = pattern.match(line.strip())
            if match:
                fpath, lnum, desc, rid = match.groups()
                if rid not in rule_ids:
                    rules.append({
                        'id': rid,
                        'name': rid,
                        'engineId': 'gdlint',
                        'cleanCodeAttribute': 'CONVENTIONAL',
                        'impacts': [{'softwareQuality': 'MAINTAINABILITY', 'severity': 'MEDIUM'}]
                    })
                    rule_ids.add(rid)
                issues.append({
                    'engineId': 'gdlint',
                    'ruleId': rid,
                    'primaryLocation': {
                        'message': desc,
                        'filePath': fpath,
                        'textRange': {'startLine': int(lnum)}
                    },
                    'impacts': [{'softwareQuality': 'MAINTAINABILITY', 'severity': 'MEDIUM'}]
                })

with open('$TEMP_JSON', 'w') as f:
    json.dump({'rules': rules, 'issues': issues}, f, indent=2)

print(f"DEBUG: Issue trovate e convertite: {len(issues)}")
EOF

# 3. Controllo critico: se il JSON è vuoto, non ha senso procedere
ISSUE_COUNT=$(grep -c "ruleId" "$TEMP_JSON" || echo 0)
if [ "$ISSUE_COUNT" -eq 0 ]; then
    echo "❌ Errore: Nessuna issue trovata nel JSON. Controllo interrotto."
    rm -f "$TEMP_RAW" "$TEMP_JSON"
    exit 1
fi

# 4. Docker Scanner
echo "3. Lancio Docker Scanner..."
docker run --rm \
  --add-host=host.docker.internal:host-gateway \
  -e SONAR_HOST_URL="$SONAR_URL" \
  -e SONAR_TOKEN="$SONAR_TOKEN" \
  -v "$(pwd)":/usr/src \
  sonarsource/sonar-scanner-cli:latest \
  -Dsonar.projectKey="$PROJECT_KEY" \
  -Dsonar.sources=. \
  -Dsonar.inclusions="**/*.gd" \
  -Dsonar.externalIssuesReportPaths="$TEMP_JSON"

# 5. Pulizia finale
rm -f "$TEMP_RAW" "$TEMP_JSON"
echo "✅ Analisi completata con successo."
