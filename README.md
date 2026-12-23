# Painel da Minuti

Aplicação em HTML, CSS e JavaScript com identidade vermelha e azul-escuro, conectada ao Supabase. O banco exclusivo `minuti-painel` já está configurado e as duas migrações SQL foram aplicadas.

## Publicar no GitHub Pages

1. Extraia o ZIP e crie um repositório com o nome `painel-da-minuti`.
2. Envie `index.html`, `config.js`, `.nojekyll` e, se desejar, este README para a raiz do repositório. Os arquivos SQL são referência de instalação e não precisam ser publicados.
3. Abra **Settings → Pages**, selecione **Deploy from a branch**, branch `main`, pasta `/ (root)`, e salve.
4. Acesse o endereço gerado. No Supabase, em Authentication → URL Configuration, configure o **Site URL** com o endereço do GitHub Pages para que a confirmação de e-mail retorne ao painel.

## Primeiro acesso

O e-mail autorizado para administração é **admin@minutistudio.com**.

- Na página publicada, digite esse e-mail e escolha uma senha forte. Clique em **Criar primeiro acesso**.
- Confirme o e-mail enviado pelo Supabase. Volte ao painel e entre.
- Alternativamente, no Supabase, em Authentication → Users, crie o usuário com esse e-mail, uma senha forte e confirmação automática de e-mail, quando disponível.
- Nenhuma senha está gravada no HTML, JavaScript ou GitHub. O banco começa sem compromissos fictícios.

## Gestão de acessos

No menu **Acessos**, clique em **Criar acesso**. Informe nome, e-mail e perfil. A pessoa deve usar o e-mail autorizado na tela de login e clicar em Criar primeiro acesso para definir sua própria senha, confirmando o e-mail.

Perfis:
- **Administrador**: cadastro e edição de compromissos, avisos, solicitações e gestão de acessos;
- **Funcionário**: consulta agenda e avisos; cria solicitações e sugestões, consulta as solicitações da equipe e edita somente as próprias;
- **TV**: somente leitura dos compromissos de hoje e dos avisos ativos, sem acesso às solicitações de clientes.

É possível editar ou revogar acessos diretamente pelo painel. A autorização é vinculada ao e-mail confirmado e atualizada no banco. O próprio administrador não pode revogar ou reduzir o próprio perfil pelo painel.

## Solicitações de clientes

No menu **Solicitações**, registre o cliente, título, descrição, tipo (solicitação/sugestão), prioridade e situação (pendente, em andamento ou resolvido). O banco registra automaticamente a autoria e data do registro. A exclusão é exclusiva da administração.

## Painel para TV

- Use uma conta com perfil TV, criada em Acessos. Ao entrar, o painel abre diretamente no modo TV.
- Em qualquer computador, o administrador e um funcionário podem clicar em **Abrir painel TV**. Em seguida, clique em **Tela cheia**.
- Os dados são consultados em intervalos de 10 segundos e no foco da janela. O horário da última sincronização aparece no painel. A tela precisa de internet.
- É possível usar a URL com `?tv=1` para entrar diretamente na visão TV.

## Backup e banco

Em Gerenciar, o administrador pode exportar e importar os compromissos e avisos em formato JSON. A importação acrescenta novos registros, sem substituir os existentes; pode gerar duplicatas. As solicitações e autorizações permanecem no banco e não fazem parte desse JSON.

As tabelas possuem RLS: as permissões são verificadas no servidor e não apenas na interface. A chave presente em `config.js` é exclusivamente publicável, própria para frontend. Não adicione chaves secretas, service_role ou senhas ao repositório.

`banco.sql` e `atualizacao-solicitacoes-e-acessos.sql` documentam as migrações. **Não execute novamente no projeto vinculado, pois já foram aplicadas.** Para outro projeto, execute as duas na ordem indicada e substitua URL/chave publicável em config.js.

O SDK Supabase é carregado por CDN com versão fixada. A aplicação precisa de internet.
