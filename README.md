# hydra-pbsdsh-compat

Intel MPI Hydra が Torque `pbsdsh` を使って `hydra_bstrap_proxy` を起動するときの、オプション互換性を補正するための小さなラッパースクリプトです。

## 背景

Intel MPI の `mpirun` / `mpiexec.hydra` は、複数ノードで MPI プロセスを起動するために Hydra プロセスマネージャを使います。

PBS/Torque 環境では、Hydra の launcher として `pbsdsh` を使うことがあります。しかし、環境によっては Hydra が渡す `pbsdsh` 用オプションと、Torque 側の `pbsdsh` が受け付けるオプションが一致しないことがあります。

この環境では、Hydra が概ね次のような形式で `pbsdsh` を呼んでいました。

```sh
pbsdsh -q -x <hostname> hydra_bstrap_proxy ...
```

一方、Torque `pbsdsh` は次の形式を期待していました。

```sh
pbsdsh -h <hostname> hydra_bstrap_proxy ...
```

そのため、`hydra_bstrap_proxy` の起動前に `pbsdsh` の引数解釈で失敗していました。

## このラッパーが行うこと

このラッパーは、Hydra から呼ばれる `pbsdsh` の代わりに配置し、引数を Torque `pbsdsh` 用に変換してから本物の `pbsdsh` を実行します。

主な変換は次の2つです。

```text
-q        -> 削除
-x host   -> -h host に変換
```

つまり、Hydra から次のように呼ばれた場合、

```sh
pbsdsh -q -x node001 hydra_bstrap_proxy ...
```

ラッパーは最終的に次のように本物の Torque `pbsdsh` を呼びます。

```sh
/usr/local/bin/pbsdsh -h node001 hydra_bstrap_proxy ...
```

## ラッパースクリプト

例えば、次の内容を `pbsdsh` という名前で保存します。

```sh
#!/bin/sh

real_pbsdsh=/usr/local/bin/pbsdsh

if [ ! -x "$real_pbsdsh" ]; then
	  echo "pbsdsh wrapper: real pbsdsh not executable: $real_pbsdsh" >&2
	    exit 127
		fi

		out_args=""

		while [ "$#" -gt 0 ]; do
			  case "$1" in
			      -q)
				        shift
						      ;;
							      -x)
								        if [ "$#" -lt 2 ]; then
											        echo "pbsdsh wrapper: -x requires a hostname" >&2
													        exit 2
															      fi
																        out_args="$out_args -h $2"
																		      shift 2
																			        ;;
																					    *)
																						      break
																							        ;;
																									  esac
																									  done

																									  for arg in "$@"; do
																										    escaped=$(printf "%s" "$arg" | sed "s/'/'\\''/g")
																											  out_args="$out_args '$escaped'"
																											  done

																											  eval "exec \"$real_pbsdsh\"$out_args"
																											  ```

																											  `real_pbsdsh` には、本物の Torque `pbsdsh` の絶対パスを指定してください。

																											  この環境では、次のバイナリを本物の `pbsdsh` として使っています。

																											  ```sh
																											  /usr/local/bin/pbsdsh
																											  ```

## インストール例

ラッパーを専用ディレクトリに置きます。

```sh
mkdir -p "$HOME/hydra-wrap/bin"
cp pbsdsh "$HOME/hydra-wrap/bin/pbsdsh"
chmod +x "$HOME/hydra-wrap/bin/pbsdsh"
```

既存の `/usr/local/bin/pbsdsh` や `$HOME/bin/pbsdsh` は上書きしないことを推奨します。

## ジョブスクリプトでの使い方

PBS/Torque のジョブスクリプトでは、`mpirun` や `palmrun` を実行する前に、ラッパーのディレクトリを `PATH` の先頭に追加します。

```sh
export PATH="$HOME/hydra-wrap/bin:$PATH"
export I_MPI_HYDRA_BOOTSTRAP=pbsdsh
```

`palmrun` のように内部で `mpirun` を呼ぶツールでも、`PATH` が継承されれば、Hydra が `pbsdsh` を探すときにこのラッパーが先に見つかります。

より明示的に指定したい場合は、次も設定します。

```sh
export I_MPI_HYDRA_BOOTSTRAP_EXEC="$HOME/hydra-wrap/bin/pbsdsh"
```

ジョブスクリプトの例です。

```sh
#!/bin/sh
#PBS -N palm_test
#PBS -l nodes=2:ppn=24
#PBS -l walltime=01:00:00
#PBS -j oe

cd "$PBS_O_WORKDIR" || exit 1

export PATH="$HOME/hydra-wrap/bin:$PATH"
export I_MPI_HYDRA_BOOTSTRAP=pbsdsh
export I_MPI_HYDRA_BOOTSTRAP_EXEC="$HOME/hydra-wrap/bin/pbsdsh"

echo "which pbsdsh = $(which pbsdsh)"
echo "I_MPI_HYDRA_BOOTSTRAP=$I_MPI_HYDRA_BOOTSTRAP"
echo "I_MPI_HYDRA_BOOTSTRAP_EXEC=$I_MPI_HYDRA_BOOTSTRAP_EXEC"

palmrun ...
```

`mpirun` を直接使う場合は、次のように実行します。

```sh
mpirun -launcher pbsdsh \
  -launcher-exec "$HOME/hydra-wrap/bin/pbsdsh" \
    -np 4 ./your_mpi_program
	```

	または、環境変数で指定したうえで通常通り実行します。

	```sh
	export PATH="$HOME/hydra-wrap/bin:$PATH"
	export I_MPI_HYDRA_BOOTSTRAP=pbsdsh
	export I_MPI_HYDRA_BOOTSTRAP_EXEC="$HOME/hydra-wrap/bin/pbsdsh"

	mpirun -np 4 ./your_mpi_program
	```

## 動作確認

まず、`pbsdsh` がラッパーを指していることを確認します。

```sh
which pbsdsh
```

期待される出力例です。

```text
/home/omae/hydra-wrap/bin/pbsdsh
```

次に、Intel MPI Hydra のデバッグ出力を有効にして小さなテストを行います。

```sh
export I_MPI_DEBUG=5
mpirun -np 2 hostname
```

PBS/Torque ジョブ内で `hydra_bstrap_proxy` が正常に起動すれば、複数ノードでの MPI 実行に進めます。

## 注意点

このラッパーは、Intel MPI Hydra が `pbsdsh` に渡す一部のオプションを Torque `pbsdsh` 用に補正するものです。

すべての PBS/Torque 環境で必要とは限りません。また、Intel MPI、Hydra、PBS/Torque、`pbsdsh` の実装やバージョンが変わると、必要な変換も変わる可能性があります。

本物の `pbsdsh` をラッパーと同じパスに置くと、再帰呼び出しになる危険があります。そのため、ラッパー内では本物の `pbsdsh` を絶対パスで指定してください。

