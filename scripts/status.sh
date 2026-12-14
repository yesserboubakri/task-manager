#!/usr/bin/env bash
# Read-only project status check. Prints no secrets (only variable names and lengths).
# Usage: ./scripts/status.sh              (fast)
#        WITH_PLAN=1 ./scripts/status.sh  (also runs terraform plan, needs AWS access)
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
REGION="${AWS_REGION:-eu-north-1}"

section() { printf '\n=== %s ===\n' "$1"; }
have() { command -v "$1" >/dev/null 2>&1; }

section "Date"
date

section "Tools"
for t in node npm git terraform aws docker kubectl; do
  if have "$t"; then
    case "$t" in
      terraform) v="$(terraform version 2>/dev/null | head -1)" ;;
      kubectl)   v="$(kubectl version --client 2>&1 | head -1)" ;;
      *)         v="$($t --version 2>&1 | head -1)" ;;
    esac
    echo "$t: $v"
  else
    echo "$t: not installed"
  fi
done

section "Git"
git status -sb | head -20
echo "--- last 5 commits"
git --no-pager log --oneline -5
echo "--- tracked terraform files"
git ls-files terraform
echo "--- is terraform.tfstate ignored?"
git check-ignore -v terraform/terraform.tfstate 2>/dev/null || echo "NOT ignored (or no state file)"

section "Layout"
ls -a | head -30

section "README status markers"
if [ -f README.md ]; then
  echo "done: $(grep -c '✅' README.md)   in progress: $(grep -c '🚧' README.md)   planned: $(grep -c '🔜' README.md)"
  grep -n '🚧\|🔜' README.md | head -30
else
  echo "README.md missing"
fi

section "PostgreSQL"
if have pg_lsclusters; then pg_lsclusters; else echo "pg_lsclusters not found"; fi

section "Backend (localhost:3000)"
curl -sS --max-time 3 localhost:3000/health; echo " (exit code: $?)"

section "backend/.env (names and value lengths only)"
if [ -f backend/.env ]; then
  awk -F= 'NF>0 && $1!="" { print $1 " -> " length(substr($0, index($0,"=")+1)) " chars" }' backend/.env
else
  echo "backend/.env missing"
fi

section "Frontend (localhost:5173)"
curl -sS -o /dev/null --max-time 3 -w "HTTP %{http_code}\n" localhost:5173 2>&1
if [ -d frontend/node_modules ]; then echo "frontend/node_modules: present"; else echo "frontend/node_modules: missing"; fi

section "Terraform (local state, no AWS call)"
if [ -d terraform ] && have terraform; then
  terraform -chdir=terraform state list 2>&1 | head -20
  echo "--- instance"
  terraform -chdir=terraform state show -no-color aws_instance.taskmanager_ec2 2>/dev/null \
    | grep -E '^\s*(# aws_instance|id |instance_state|instance_type)'
  echo "--- security group description in main.tf"
  grep -n 'description' terraform/main.tf
else
  echo "no terraform directory or terraform not installed"
fi

section "AWS"
if have aws; then
  out="$(aws sts get-caller-identity --no-cli-pager --cli-connect-timeout 5 --cli-read-timeout 10 --query Arn --output text 2>&1)"; rc=$?
  if [ $rc -eq 0 ]; then echo "caller: ${out##*/}"; else echo "AWS call failed (exit $rc): $(echo "$out" | head -2)"; fi

  IID="$(terraform -chdir=terraform state show -no-color aws_instance.taskmanager_ec2 2>/dev/null | awk '$1=="id"{gsub(/"/,"",$3); print $3; exit}')"
  if [ -n "$IID" ]; then
    echo "instance $IID state:"
    aws ec2 describe-instances --instance-ids "$IID" --region "$REGION" --no-cli-pager \
      --cli-connect-timeout 5 --cli-read-timeout 10 \
      --query 'Reservations[].Instances[].State.Name' --output text 2>&1 | head -2
  fi
else
  echo "aws cli not installed"
fi

if [ "${WITH_PLAN:-0}" = "1" ]; then
  section "terraform plan (summary)"
  terraform -chdir=terraform plan -no-color -input=false -lock=false 2>&1 \
    | grep -E 'Plan:|No changes|Error|tainted|must be replaced|forces replacement' | head -20
fi

printf '\n=== done ===\n'
