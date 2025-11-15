#!/bin/bash

# Setup Environment for mTLS POC
# Installs all necessary tools and verifies prerequisites

set -e

echo "🔧 Setting up mTLS POC Environment"
echo "==================================="
echo ""

# Check if running on Linux
if [[ "$OSTYPE" != "linux-gnu"* ]]; then
    echo "⚠️  This script is designed for Linux. Some commands may need adjustment for other OS."
fi

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check and install prerequisites
echo "📋 Checking prerequisites..."
echo ""

# 1. Azure CLI
if command_exists az; then
    echo "✅ Azure CLI installed: $(az version --query '\"azure-cli\"' -o tsv)"
else
    echo "❌ Azure CLI not found. Installing..."
    curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
fi

# 2. kubectl
if command_exists kubectl; then
    echo "✅ kubectl installed: $(kubectl version --client --short 2>/dev/null || echo 'version check failed')"
else
    echo "❌ kubectl not found. Installing..."
    curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
    sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
    rm kubectl
fi

# 3. Terraform
if command_exists terraform; then
    echo "✅ Terraform installed: $(terraform version -json | jq -r '.terraform_version')"
else
    echo "❌ Terraform not found. Installing..."
    wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
    echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
    sudo apt update && sudo apt install -y terraform
fi

# 4. Helm
if command_exists helm; then
    echo "✅ Helm installed: $(helm version --short)"
else
    echo "❌ Helm not found. Installing..."
    curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

# 5. jq
if command_exists jq; then
    echo "✅ jq installed"
else
    echo "❌ jq not found. Installing..."
    sudo apt-get update && sudo apt-get install -y jq
fi

# 6. Vault CLI
if command_exists vault; then
    echo "✅ Vault CLI installed: $(vault version | head -n1)"
else
    echo "❌ Vault CLI not found. Installing..."
    wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
    sudo apt update && sudo apt install -y vault
fi

# 7. k6 (load testing)
if command_exists k6; then
    echo "✅ k6 installed: $(k6 version)"
else
    echo "❌ k6 not found. Installing..."
    sudo gpg -k
    sudo gpg --no-default-keyring --keyring /usr/share/keyrings/k6-archive-keyring.gpg --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys C5AD17C747E3415A3642D57D77C6C491D6AC1D69
    echo "deb [signed-by=/usr/share/keyrings/k6-archive-keyring.gpg] https://dl.k6.io/deb stable main" | sudo tee /etc/apt/sources.list.d/k6.list
    sudo apt-get update
    sudo apt-get install -y k6
fi

# 8. Python3 and pip
if command_exists python3; then
    echo "✅ Python3 installed: $(python3 --version)"
else
    echo "❌ Python3 not found. Installing..."
    sudo apt-get install -y python3 python3-pip
fi

# 9. .NET SDK 8
if command_exists dotnet; then
    echo "✅ .NET SDK installed: $(dotnet --version)"
else
    echo "❌ .NET SDK not found. Installing..."
    wget https://dot.net/v1/dotnet-install.sh -O dotnet-install.sh
    chmod +x dotnet-install.sh
    ./dotnet-install.sh --channel 8.0
    rm dotnet-install.sh
    echo 'export DOTNET_ROOT=$HOME/.dotnet' >> ~/.bashrc
    echo 'export PATH=$PATH:$HOME/.dotnet' >> ~/.bashrc
fi

echo ""
echo "==================================="
echo "✅ Environment setup complete!"
echo "==================================="
echo ""
echo "📝 Next steps:"
echo "   1. Login to Azure: az login"
echo "   2. Set Azure subscription: az account set --subscription <subscription-id>"
echo "   3. Deploy infrastructure: cd infrastructure/terraform/azure && terraform init && terraform apply"
echo "   4. Configure kubectl: az aks get-credentials --resource-group mtlspoc-dev-rg --name mtlspoc-dev-aks"
echo "   5. Deploy solutions: ./scripts/deploy-all.sh"
echo ""
