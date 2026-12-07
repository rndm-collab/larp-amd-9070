//! Small xtask: `cargo xtask cpu-report <sample file>` prints the CPU profile
//! made by LARP_CPU_SAMPLE. The sampler writes the file name to the run log.

mod cpu;

use std::path::PathBuf;

use anyhow::Result;
use clap::{Parser, Subcommand};

#[derive(Parser)]
#[command(name = "xtask")]
struct Cli {
    #[command(subcommand)]
    command: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Which functions the CPU time went to, by thread group and subsystem.
    CpuReport {
        /// The sample file named in the log's "LARP_CPU_SAMPLE: written to" line.
        run: String,
        /// The executable sampled, if it has moved.
        #[arg(long)]
        exe: Option<PathBuf>,
        /// Functions listed per group.
        #[arg(long, default_value_t = 25)]
        top: usize,
        /// Only callers of functions whose name holds this text.
        #[arg(long)]
        who: Option<String>,
        /// Only source lines of samples in functions whose name holds this text.
        #[arg(long)]
        lines: Option<String>,
    },
}

fn main() -> Result<()> {
    match Cli::parse().command {
        Cmd::CpuReport {
            run,
            exe,
            top,
            who,
            lines,
        } => cpu::report(&run, exe.as_deref(), top, who.as_deref(), lines.as_deref()),
    }
}
