create database PedroUni5by5
go
use PedroUni5by5
go


create table Livro
(
	ISBN varchar(20) not null,
	Titulo varchar(100) not null,
	Editora varchar(50) null,
	Ano_Publicacao int null,
	Quantidade_Disponivel int not null default 0

	constraint pk_Livro primary key (ISBN),
	constraint ck_Livro_Quantidade check (Quantidade_Disponivel >= 0)
)

create table Usuario
(
	Id int identity(1,1) not null,
	Nome_Completo varchar(100) not null,
	Email varchar(320) not null,
	Telefone varchar(15) null,
	Data_Cadastro date not null default getdate()

	constraint pk_Usuario primary key (Id),
	constraint uq_Usuario_Email unique (Email)
)

create table Autor
(
	Id int identity(1,1) not null,
	Nome varchar(100) not null,
	Nacionalidade varchar(30) null

	constraint pk_Autor primary key (Id)
)

create table Livro_Autor
(
	Id_ISBN varchar(20) not null,
	Id_Autor int not null

	constraint pk_Livro_Autor primary key (Id_ISBN, Id_Autor),
	constraint fk_Livro_Autor_Id_ISBN foreign key (Id_ISBN) references Livro(ISBN),
	constraint fk_Livro_Autor_Id_Autor foreign key (Id_Autor) references Autor(Id)
)

create table Emprestimo
(
	Id int identity(1,1) not null,
	Id_Usuario int not null,
	Id_ISBN varchar(20) not null,
	Data_Emprestimo date not null default getdate(),
	Data_Prevista_Devolucao date not null,
	Data_Real_Devolucao date null,
	Situacao varchar(20) not null default 'Ativo'

	constraint pk_Emprestimo primary key (Id),
	constraint fk_Emprestimo_Usuario foreign key (Id_Usuario) references Usuario(Id),
	constraint fk_Emprestimo_Livro foreign key (Id_ISBN) references Livro(ISBN),
	constraint ck_Emprestimo_Situacao check (Situacao in ('Ativo', 'Devolvido', 'Atrasado'))
)
go

--------------------------------------------------
-- PROCEDURES
--------------------------------------------------

create or alter proc Cadastrar_Livro
	@ISBN varchar(20),
	@Titulo varchar(100),
	@Editora varchar(50) = null,
	@Ano_Publicacao int = null,
	@Quantidade int
as
begin
set nocount on;

	if (@Quantidade < 0)
	begin
		print 'A quantidade não pode ser negativa!'
		return
	end

	insert into Livro
	(
		ISBN,
		Titulo,
		Editora,
		Ano_Publicacao,
		Quantidade_Disponivel
	)
	values
	(
		@ISBN,
		@Titulo,
		@Editora,
		@Ano_Publicacao,
		@Quantidade
	)

	print 'Livro cadastrado com sucesso!'
end
go

create or alter proc Cadastrar_Usuario
	@Nome_Completo varchar(100),
	@Email varchar(320),
	@Telefone varchar(15) = null
as
begin
set nocount on;

	insert into Usuario
	(
		Nome_Completo,
		Email,
		Telefone
	)
	values
	(
		@Nome_Completo,
		@Email,
		@Telefone
	)

	print 'Usuário cadastrado com sucesso!'
end
go

create or alter proc Cadastrar_Autor
	@Nome varchar(100),
	@Nacionalidade varchar(30) = null
as
begin
set nocount on;

	insert into Autor
	(
		Nome,
		Nacionalidade
	)
	values
	(
		@Nome,
		@Nacionalidade
	)

	print 'Autor cadastrado com sucesso!'
end
go

create or alter proc Vincular_Autor_Livro
	@Id_ISBN varchar(20),
	@Id_Autor int
as
begin
set nocount on;

	insert into Livro_Autor
	(
		Id_ISBN,
		Id_Autor
	)
	values
	(
		@Id_ISBN,
		@Id_Autor
	)

	print 'Autor vinculado ao livro!'
end
go

create or alter proc Atualizar_Emprestimos_Atrasados
as
begin
set nocount on;

	update Emprestimo
	set Situacao = 'Atrasado'
	where Situacao = 'Ativo'
	and Data_Prevista_Devolucao < cast(getdate() as date)
end
go

create or alter proc Realizar_Emprestimo
	@Id_Usuario int,
	@Id_ISBN varchar(20)
as
begin
set nocount on;

	declare @Quantidade int

	if not exists (select 1 from Usuario where Id = @Id_Usuario)
	begin
		print 'Usuário não encontrado!'
		return
	end

	-- garante que os atrasos estão atualizados antes de validar
	exec Atualizar_Emprestimos_Atrasados

	if exists
	(
		select 1
		from Emprestimo
		where Id_Usuario = @Id_Usuario
		and Situacao = 'Atrasado'
	)
	begin
		print 'Usuário possui empréstimo atrasado!'
		return
	end

	select @Quantidade = Quantidade_Disponivel
	from Livro
	where ISBN = @Id_ISBN

	if (@Quantidade is null)
	begin
		print 'Livro não encontrado!'
		return
	end

	if (@Quantidade <= 0)
	begin
		print 'Livro sem exemplares disponíveis!'
		return
	end

	insert into Emprestimo
	(
		Id_Usuario,
		Id_ISBN,
		Data_Prevista_Devolucao
	)
	values
	(
		@Id_Usuario,
		@Id_ISBN,
		dateadd(day, 7, cast(getdate() as date))
	)

	update Livro
	set Quantidade_Disponivel = Quantidade_Disponivel - 1
	where ISBN = @Id_ISBN

	print 'Empréstimo realizado com sucesso!'
end
go

create or alter proc Realizar_Devolucao
	@Id_Emprestimo int
as
begin
set nocount on;

	declare
		@Id_ISBN varchar(20),
		@Data_Real_Devolucao date

	select
		@Id_ISBN = Id_ISBN,
		@Data_Real_Devolucao = Data_Real_Devolucao
	from Emprestimo
	where Id = @Id_Emprestimo

	if (@Id_ISBN is null)
	begin
		print 'Empréstimo não encontrado!'
		return
	end

	if (@Data_Real_Devolucao is not null)
	begin
		print 'Livro já devolvido!'
		return
	end

	update Emprestimo
	set Data_Real_Devolucao = cast(getdate() as date),
		Situacao = 'Devolvido'
	where Id = @Id_Emprestimo

	update Livro
	set Quantidade_Disponivel = Quantidade_Disponivel + 1
	where ISBN = @Id_ISBN

	print 'Devolução realizada com sucesso!'
end
go

create or alter proc Repor_Estoque
	@Id_ISBN varchar(20),
	@Quantidade int
as
begin
set nocount on;

	if not exists (select 1 from Livro where ISBN = @Id_ISBN)
	begin
		print 'Livro não encontrado!'
		return
	end

	if (@Quantidade <= 0)
	begin
		print 'A quantidade deve ser maior que zero!'
		return
	end

	update Livro
	set Quantidade_Disponivel = Quantidade_Disponivel + @Quantidade
	where ISBN = @Id_ISBN

	print 'Estoque atualizado com sucesso!'
end
go


exec Cadastrar_Livro '9788576082675', 'Código Limpo', 'Alta Books', 2009, 2
exec Cadastrar_Livro '9788582600184', 'Estruturas de Dados e Algoritmos em Java', 'Bookman', 2013, 1

exec Cadastrar_Autor 'Robert C. Martin', 'Americana'
exec Cadastrar_Autor 'Michael T. Goodrich', 'Americana'
exec Cadastrar_Autor 'Roberto Tamassia', null

exec Vincular_Autor_Livro '9788576082675', 1
exec Vincular_Autor_Livro '9788582600184', 2
exec Vincular_Autor_Livro '9788582600184', 3   -- livro com coautoria

exec Cadastrar_Usuario 'Lucas Almeida', 'lucas.almeida@uni5by5.edu.br', '16997451230'
exec Cadastrar_Usuario 'Camila Rocha', 'camila.rocha@uni5by5.edu.br'
exec Cadastrar_Usuario 'Rafael Costa', 'rafael.costa@uni5by5.edu.br', '16981234567'

-- Lucas e Camila pegam os dois exemplares de Código Limpo
exec Realizar_Emprestimo 1, '9788576082675'
exec Realizar_Emprestimo 2, '9788576082675'

-- Rafael tenta pegar o mesmo livro (sem exemplares)
exec Realizar_Emprestimo 3, '9788576082675'

-- Testes de erro: livro e usuario inexistentes
exec Realizar_Emprestimo 3, '0000000000000'
exec Realizar_Emprestimo 999, '9788576082675'

-- Lucas devolve e Rafael agora consegue pegar
exec Realizar_Devolucao 1
exec Realizar_Devolucao 1   -- ja devolvido
exec Realizar_Emprestimo 3, '9788576082675'

-- Camila fica com atraso (empréstimo 2 vencido há 3 dias)
update Emprestimo
set Data_Prevista_Devolucao = dateadd(day, -3, getdate())
where Id = 2

exec Atualizar_Emprestimos_Atrasados

-- Camila está atrasada, deve ser bloqueada
exec Realizar_Emprestimo 2, '9788582600184'

-- Camila devolve e depois consegue emprestar
exec Realizar_Devolucao 2
exec Realizar_Emprestimo 2, '9788582600184'

-- reposição de estoque
exec Repor_Estoque '9788582600184', 2
exec Repor_Estoque '0000000000000', 1   -- livro inexistente
exec Repor_Estoque '9788582600184', 0   -- quantidade inválida

-- quantidade negativa
exec Cadastrar_Livro '1111111111111', 'Livro de Teste', null, null, -2
go

--------------------------------------------------
-- CONSULTAS
--------------------------------------------------

select * from Livro

select * from Usuario

select * from Autor

select
	L.ISBN,
	L.Titulo,
	A.Nome as Autor
from Livro L
inner join Livro_Autor LA
	on L.ISBN = LA.Id_ISBN
inner join Autor A
	on LA.Id_Autor = A.Id

select
	E.Id,
	U.Nome_Completo,
	L.Titulo,
	E.Data_Emprestimo,
	E.Data_Prevista_Devolucao,
	E.Data_Real_Devolucao,
	E.Situacao
from Emprestimo E
inner join Usuario U
	on E.Id_Usuario = U.Id
inner join Livro L
	on E.Id_ISBN = L.ISBN