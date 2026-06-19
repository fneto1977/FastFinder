#!/bin/bash
set -e

# Caminho para o desenvolvedor do Xcode
export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"

echo "🧹 1. Limpando pastas temporárias e imagens antigas..."
rm -rf ./dmg_source
rm -f FastFinder_v0.1.2.dmg

echo "🏗️ 2. Compilando o projeto em modo Release..."
xcodebuild -workspace FastFinder.xcworkspace -scheme FastFinder -configuration Release clean build

echo "🔍 3. Localizando o local de build..."
BUILD_DIR=$(xcodebuild -workspace FastFinder.xcworkspace -scheme FastFinder -configuration Release -showBuildSettings | grep -m 1 "BUILT_PRODUCTS_DIR" | awk -F " = " '{print $2}')

if [ -z "$BUILD_DIR" ] || [ ! -d "$BUILD_DIR/FastFinder.app" ]; then
    echo "❌ Erro: Não foi possível localizar o FastFinder.app compilado em $BUILD_DIR/FastFinder.app."
    exit 1
fi

echo "📂 4. Preparando o diretório de origem do DMG..."
mkdir -p ./dmg_source

# Copia o app compilado para a pasta temporária
cp -R "$BUILD_DIR/FastFinder.app" ./dmg_source/

# Cria um link simbólico para a pasta de Aplicações do macOS (para o fluxo de arrastar e soltar)
ln -s /Applications ./dmg_source/Applications

echo "💿 5. Gerando a imagem de disco DMG com hdiutil..."
hdiutil create -volname "FastFinder v0.1.2" -srcfolder ./dmg_source -ov -format UDZO FastFinder_v0.1.2.dmg

echo "🧹 6. Limpando arquivos temporários..."
rm -rf ./dmg_source

echo "✨ Sucesso! O arquivo 'FastFinder_v0.1.2.dmg' foi gerado com sucesso no diretório raiz do projeto!"
