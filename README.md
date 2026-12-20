# 3D-Ryl Factory

Aplicação web responsiva (celular e computador) para administrar produtos, catálogo, vendas e clientes da 3D-Ryl.

## Recursos
- Painel com resumo de vendas, pedidos, produtos, clientes e estoque.
- Cadastro, edição e exclusão de produtos com preço, custo e estoque.
- Catálogo de produtos.
- Registro de vendas, baixa automática do estoque e estado pago/pendente.
- Cadastro de clientes.
- Exportação de backup JSON.
- Interface em espanhol e português.
- PWA básico com suporte offline após primeira abertura.

## Como usar
Abra `index.html` no navegador ou publique o repositório com GitHub Pages (Settings → Pages → Deploy from a branch → main → /(root)). A aplicação funciona sem compilação ou instalação.

## Importante sobre privacidade e dados
Esta primeira versão salva os dados no armazenamento local do navegador. Não existe ainda autenticação real, banco de dados remoto nem sincronização entre dispositivos/usuários. Não use dados confidenciais nem prometa acesso privado a clientes até integrar backend, autenticação e permissões.

## Download
No GitHub: Code → Download ZIP.

## Gerar instaladores para Windows e Android
1. Abra a aba **Actions** deste repositório no GitHub.
2. Selecione **Build 3D-Ryl Factory installers**.
3. Clique em **Run workflow** e confirme em **Run workflow**.
4. Quando os dois trabalhos terminarem, abra a execução e baixe os artefatos:
   - `3D-Ryl-Factory-Windows-EXE`: instalador portátil `.exe`.
   - `3D-Ryl-Factory-Android-APK`: APK de teste para Android.

O APK gerado pelo fluxo é uma versão **debug**, adequada para instalação de teste; não é um APK de publicação assinado para Google Play. A versão Windows é portátil. Os arquivos só aparecem para download depois que a execução do GitHub Actions terminar com sucesso.

A geração dos instaladores não adiciona autenticação, banco de dados remoto ou sincronização. Os dados continuam locais em cada aparelho.
